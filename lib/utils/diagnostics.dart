import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Writes what happens during playback to files on the phone, to investigate
/// problems with Android Auto that only show up in the car.
///
/// Each start of the app writes two files to
/// Android/data/com.imrahil.rockserwis_podcaster/files/diagnostics:
/// - `<time>-app.log`: the calls from Android Auto (and other controllers)
///   and what the app did, written line by line so that nothing is lost when
///   the app is killed.
/// - `<time>-logcat.log`: everything this process logged, including the
///   native side of the plugins.
///
/// Never log cookies, tokens or request headers here.
abstract final class Diagnostics {
  static const _keepFiles = 40;

  static File? _file;
  static final _sinceStart = Stopwatch()..start();

  static bool get enabled => _file != null;

  static Future<void> start() async {
    if (!Platform.isAndroid) return;
    try {
      final storage = await getExternalStorageDirectory();
      if (storage == null) return;
      final dir = Directory(p.join(storage.path, 'diagnostics'));
      await dir.create(recursive: true);
      await _deleteOldFiles(dir);

      final name = DateTime.now()
          .toIso8601String()
          .split('.')
          .first
          .replaceAll(':', '-');
      _file = File(p.join(dir.path, '$name-app.log'));
      log('app', 'started, pid $pid, ${Platform.operatingSystemVersion}');

      // An app may read its own log. Rotates at 2 MB, keeping 3 files.
      await Process.start('logcat', [
        '--pid=$pid',
        '-v',
        'threadtime',
        '-f',
        p.join(dir.path, '$name-logcat.log'),
        '-r',
        '2048',
        '-n',
        '3',
      ]);
    } catch (e) {
      log('app', 'could not start diagnostics completely: $e');
    }

    if (!enabled) return;
    // audio_service reports failures to publish the playback state, episode
    // or queue only here.
    AudioService.asyncError.listen((e) => log('audio_service', 'ERROR $e'));
    AppLifecycleListener(
      onStateChange: (state) => log('app', 'lifecycle ${state.name}'),
    );
    Connectivity().onConnectivityChanged.listen(
          (types) =>
              log('network', types.map((type) => type.name).join(', ')),
          onError: (Object e) => log('network', 'ERROR $e'),
        );
  }

  /// Appends a line, e.g. `12:03:04.567 +1234ms [hidden] auto: play()`, with
  /// the time since the app started and whether it is visible.
  static void log(String area, String message) {
    final file = _file;
    if (file == null) return;
    final time = DateTime.now().toIso8601String().split('T').last;
    final visible = WidgetsBinding.instance.lifecycleState?.name ?? 'no UI';
    try {
      file.writeAsStringSync(
        '$time +${_sinceStart.elapsedMilliseconds}ms [$visible] '
        '$area: $message\n',
        mode: FileMode.append,
        flush: true,
      );
    } on FileSystemException {
      // Diagnostics must never break playback.
    }
  }

  /// Logs when [action] starts, and how long it took or how it failed.
  static Future<T> trace<T>(
    String area,
    String name,
    Future<T> Function() action, {
    String Function(T result)? describe,
  }) async {
    if (!enabled) return action();
    log(area, name);
    final watch = Stopwatch()..start();
    try {
      final result = await action();
      final details = describe == null ? '' : ': ${describe(result)}';
      log(area, '$name done in ${watch.elapsedMilliseconds}ms$details');
      return result;
    } catch (e, st) {
      log(area, '$name FAILED in ${watch.elapsedMilliseconds}ms: $e\n$st');
      rethrow;
    }
  }

  static Future<void> _deleteOldFiles(Directory dir) async {
    final files = [
      await for (final entry in dir.list())
        if (entry is File && p.basename(entry.path).contains('.log')) entry,
    ]..sort((a, b) => b.path.compareTo(a.path));
    for (final file in files.skip(_keepFiles)) {
      await file.delete();
    }
  }
}
