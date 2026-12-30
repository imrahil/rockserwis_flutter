import 'package:audio_service/audio_service.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:rockserwis_podcaster/providers/volume_boost.dart';
import 'package:rockserwis_podcaster/utils/audio_handler.dart';
import 'package:rockserwis_podcaster/utils/media_library.dart';
import 'package:rockserwis_podcaster/utils/shared_preferences_provider.dart';

part 'audio_service.g.dart';

@Riverpod(keepAlive: true)
Future<MyAudioHandler> audioService(Ref ref) async {
  // volumeBoostProvider needs the preferences to be loaded.
  await ref.read(sharedPreferencesProvider.future);

  final handler = await AudioService.init(
    builder: () => MyAudioHandler(),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.imrahil.rockserwis.podcaster',
      androidNotificationChannelName: 'Rockserwis.fm Podcast Player',
      // Keep the media playback foreground service running while paused, so
      // playback can be resumed from the background on Android 17+ (see
      // MyAudioHandler.idleTimeout). audio_service requires the notification
      // to be dismissible in that mode.
      androidNotificationOngoing: false,
      androidStopForegroundOnPause: false,
      // Rewind / fast-forward buttons in the notification and in Android Auto
      // jump as far as the in-app buttons do.
      rewindInterval: Duration(seconds: 30),
      fastForwardInterval: Duration(seconds: 30),
      androidBrowsableRootExtras: MediaLibrary.rootExtras,
    ),
  );

  // Applied here and not by the settings page, so the boost also works when
  // Android Auto starts the app without any UI.
  ref.listen(
    volumeBoostProvider,
    (_, boost) => handler.setVolumeBoost(boost.decibels),
    fireImmediately: true,
  );

  return handler;
}
