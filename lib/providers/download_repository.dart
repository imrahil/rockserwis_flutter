import 'dart:async';
import 'dart:io';

import 'package:background_downloader/background_downloader.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderListenableSelect;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:rockserwis_podcaster/api/api.dart';
import 'package:rockserwis_podcaster/models/episode.dart';
import 'package:rockserwis_podcaster/providers/download_settings.dart';
import 'package:rockserwis_podcaster/providers/episode_repository.dart';
import 'package:rockserwis_podcaster/providers/player_repository.dart';
import 'package:rockserwis_podcaster/utils/analytics.dart';
import 'package:rockserwis_podcaster/utils/logger.dart';

part 'download_repository.g.dart';

class DownloadRepository {
  DownloadRepository({required this.ref}) {
    _init();
  }

  final Ref ref;
  final FileDownloader _downloader = FileDownloader();

  final Map<int, StreamController<double>> _progressControllers = {};
  final Map<int, double> _lastProgress = {};
  final Map<int, String> _taskToEpisodeId = {};

  /// Episodes that have been enqueued but haven't reached a terminal status
  /// yet. Accounted for by [_evictToFitNewDownload] since enqueue() returns
  /// long before the file finishes writing, so completed-download usage
  /// alone underestimates what a download batch will actually use.
  final Set<int> _pendingDownloadIds = {};

  static const _estimatedFileBytes = 150 * 1024 * 1024;

  final _waitingForWifi = StreamController<void>.broadcast();

  /// Emits when a download waits for Wi-Fi because of the "Wi-Fi only"
  /// setting, so the UI can tell the user why it doesn't start: once each
  /// time the user starts a download, and for downloads the app starts
  /// itself only when no other download was queued yet.
  Stream<void> get waitingForWifi => _waitingForWifi.stream;

  void _init() {
    _downloader.updates.listen(_handleUpdate);
  }

  /// Applies the "Wi-Fi only" setting to downloads already queued, too: they
  /// keep the setting they were queued with otherwise, so turning it off
  /// would leave them waiting for Wi-Fi.
  Future<void> applyWifiOnly(bool wifiOnly) async {
    try {
      await _downloader.requireWiFi(
        wifiOnly ? RequireWiFi.forAllTasks : RequireWiFi.forNoTasks,
      );
    } catch (e, st) {
      logger.e('Could not apply the Wi-Fi only setting',
          error: e, stackTrace: st);
    }
  }

  StreamController<double> _controllerFor(int episodeId) {
    return _progressControllers.putIfAbsent(
        episodeId, () => StreamController<double>.broadcast());
  }

  /// Replays the last known progress (if any) before switching to live
  /// updates, so a subscriber that attaches mid-download (e.g. because
  /// the episode wasn't visible on screen when an auto-download started)
  /// still sees where the download currently stands.
  Stream<double> progressStream(int episodeId) async* {
    final controller = _controllerFor(episodeId);
    final last = _lastProgress[episodeId];
    if (last != null) yield last;
    yield* controller.stream;
  }

  String _taskIdFor(int episodeId) => 'episode_$episodeId';

  /// Whether a download of [episodeId] is queued or running, including one
  /// started before the app was last closed.
  Future<bool> isDownloading(int episodeId) async =>
      _pendingDownloadIds.contains(episodeId) ||
      await _downloader.taskForId(_taskIdFor(episodeId)) != null;

  Future<String> _downloadsDir() async {
    final dir = await getApplicationDocumentsDirectory();
    final downloads = Directory(p.join(dir.path, 'downloads'));
    if (!await downloads.exists()) {
      await downloads.create(recursive: true);
    }
    return downloads.path;
  }

  /// Enqueues [episode] for download. [auto] marks downloads started by the
  /// app (auto-download of favorites) rather than by the user.
  Future<void> downloadEpisode(Episode episode, {bool auto = false}) async {
    final settings = ref.read(downloadSettingsProvider);
    if (!settings.downloadsEnabled) {
      logger.w('Downloads are disabled in settings');
      return;
    }

    await _evictToFitNewDownload();

    final apiProvider = ref.read(apiRepositoryProvider);
    final dir = await _downloadsDir();
    final filename = 'episode_${episode.episodeId}.mp3';

    final task = DownloadTask(
      taskId: _taskIdFor(episode.episodeId),
      url: episode.getEpisodeUrl,
      headers: apiProvider.getHeaders(),
      filename: filename,
      baseDirectory: BaseDirectory.applicationDocuments,
      directory: 'downloads',
      updates: Updates.statusAndProgress,
      requiresWiFi: settings.wifiOnly,
      allowPause: true,
      retries: 3,
    );

    _taskToEpisodeId[episode.episodeId] =
        p.join(dir, filename); // track expected path

    _lastProgress[episode.episodeId] = 0.0;
    _controllerFor(episode.episodeId).add(0.0);
    final othersQueued = _pendingDownloadIds.isNotEmpty;
    _pendingDownloadIds.add(episode.episodeId);

    await _downloader.enqueue(task);

    if (settings.wifiOnly && (!auto || !othersQueued) && !await isOnWifi()) {
      _waitingForWifi.add(null);
    }

    ref.read(analyticsProvider).logDownloadStart(episode, auto: auto);
  }

  Future<void> cancelDownload(int episodeId) async {
    await _downloader.cancelTaskWithId(_taskIdFor(episodeId));
    _pendingDownloadIds.remove(episodeId);
    _lastProgress[episodeId] = -1;
    _controllerFor(episodeId).add(-1);
  }

  Future<void> deleteDownload(Episode episode) async {
    await cancelDownload(episode.episodeId);

    if (episode.downloadedPath != null) {
      final file = File(episode.downloadedPath!);
      if (await file.exists()) {
        await file.delete();
      }
    }

    await ref
        .read(allEpisodesProvider.notifier)
        .updateDownloadedPath(episode.episodeId, null);
  }

  void _handleUpdate(TaskUpdate update) {
    final episodeId = _parseEpisodeId(update.task.taskId);
    if (episodeId == null) return;

    if (update is TaskProgressUpdate) {
      _lastProgress[episodeId] = update.progress;
      _controllerFor(episodeId).add(update.progress);
    } else if (update is TaskStatusUpdate) {
      switch (update.status) {
        case TaskStatus.complete:
          _onComplete(episodeId, update.task);
          break;
        case TaskStatus.failed:
        case TaskStatus.canceled:
        case TaskStatus.notFound:
          _pendingDownloadIds.remove(episodeId);
          _lastProgress[episodeId] = -1;
          _controllerFor(episodeId).add(-1);
          logger.w(
              'Download ${update.status.name} for episode $episodeId: ${update.exception}');
          break;
        default:
          break;
      }
    }
  }

  Future<void> _onComplete(int episodeId, Task task) async {
    final downloadTask = task as DownloadTask;
    final filePath = await downloadTask.filePath();
    _pendingDownloadIds.remove(episodeId);
    _lastProgress[episodeId] = 1.0;
    _controllerFor(episodeId).add(1.0);
    await ref
        .read(allEpisodesProvider.notifier)
        .updateDownloadedPath(episodeId, filePath);
    logger.i('Download complete for episode $episodeId at $filePath');
    ref.read(analyticsProvider).logDownloadComplete(episodeId);

    try {
      await ref
          .read(playerRepositoryProvider.notifier)
          .onEpisodeDownloaded(episodeId, filePath);
    } catch (e, st) {
      logger.e('Could not switch playback to the downloaded file',
          error: e, stackTrace: st);
    }
  }

  Future<int> currentUsageBytes() async {
    final episodes = await ref.read(allEpisodesProvider.future);
    int total = 0;
    for (final ep in episodes) {
      final path = ep.downloadedPath;
      if (path == null) continue;
      final file = File(path);
      if (await file.exists()) {
        total += await file.length();
      }
    }
    return total;
  }

  /// Evicts oldest-played downloads until there is room for another ~150 MB file.
  /// A no-op when max storage is 0 (unlimited).
  Future<void> _evictToFitNewDownload() async {
    final settings = ref.read(downloadSettingsProvider);
    if (settings.maxStorageMb <= 0) return;

    final maxBytes = settings.maxStorageMb * 1024 * 1024;
    // Account for downloads that are still in flight (enqueued but not yet
    // complete) — otherwise a batch of auto-downloads all see the same
    // pre-batch usage snapshot and blow past the cap before eviction ever
    // catches up.
    int current = await currentUsageBytes() +
        (_pendingDownloadIds.length * _estimatedFileBytes);
    if (current + _estimatedFileBytes <= maxBytes) return;

    final playingEpisodeId =
        ref.read(playerRepositoryProvider).currentEpisode?.episodeId;
    final episodes = await ref.read(allEpisodesProvider.future);
    final candidates = episodes
        .where((e) =>
            e.downloadedPath != null && e.episodeId != playingEpisodeId)
        .toList()
      ..sort((a, b) => (a.updatedAt ?? DateTime.utc(2000, 1, 1))
          .compareTo(b.updatedAt ?? DateTime.utc(2000, 1, 1)));

    for (final ep in candidates) {
      if (current + _estimatedFileBytes <= maxBytes) break;
      final file = File(ep.downloadedPath!);
      final size = await file.exists() ? await file.length() : 0;
      await deleteDownload(ep);
      current -= size;
      logger.i('Evicted download for episode ${ep.episodeId} to free space');
    }
  }

  /// Enqueues auto-downloads for new episodes if the setting is enabled.
  Future<void> autoDownloadEpisodes(List<Episode> episodes) async {
    final settings = ref.read(downloadSettingsProvider);
    if (!settings.downloadsEnabled || !settings.autoDownloadFavorites) return;
    if (episodes.isEmpty) return;

    logger.i('Auto-downloading ${episodes.length} new favorited episodes');
    for (final ep in episodes) {
      await downloadEpisode(ep, auto: true);
    }
  }

  int? _parseEpisodeId(String taskId) {
    if (!taskId.startsWith('episode_')) return null;
    return int.tryParse(taskId.substring('episode_'.length));
  }
}

/// Whether the device is connected to Wi-Fi, which downloads need while the
/// "Wi-Fi only" setting is on.
Future<bool> isOnWifi() async =>
    _hasWifi(await Connectivity().checkConnectivity());

bool _hasWifi(List<ConnectivityResult> results) =>
    results.contains(ConnectivityResult.wifi);

@Riverpod(keepAlive: true)
DownloadRepository downloadRepository(Ref ref) {
  final repository = DownloadRepository(ref: ref);
  ref.listen(
    downloadSettingsProvider.select((settings) => settings.wifiOnly),
    (_, wifiOnly) => repository.applyWifiOnly(wifiOnly),
    fireImmediately: true,
  );
  return repository;
}

/// Whether the device is connected to Wi-Fi, updated as that changes.
@Riverpod(keepAlive: true)
Stream<bool> onWifi(Ref ref) async* {
  final connectivity = Connectivity();
  yield _hasWifi(await connectivity.checkConnectivity());
  yield* connectivity.onConnectivityChanged.map(_hasWifi);
}

@riverpod
Stream<double> downloadProgress(Ref ref, int episodeId) {
  return ref.watch(downloadRepositoryProvider).progressStream(episodeId);
}
