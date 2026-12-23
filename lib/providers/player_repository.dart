import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:rockserwis_podcaster/api/api.dart';
import 'package:rockserwis_podcaster/models/episode.dart';
import 'package:rockserwis_podcaster/models/player_state.dart';
import 'package:rockserwis_podcaster/providers/audio_service.dart';
import 'package:rockserwis_podcaster/providers/download_repository.dart';
import 'package:rockserwis_podcaster/providers/download_settings.dart';
import 'package:rockserwis_podcaster/providers/episode_repository.dart';
import 'package:rockserwis_podcaster/providers/objectbox_repository.dart';
import 'package:rockserwis_podcaster/utils/analytics.dart';
import 'package:rockserwis_podcaster/utils/audio_handler.dart';
import 'package:rockserwis_podcaster/utils/logger.dart';
import 'package:rockserwis_podcaster/utils/media_library.dart';

part 'player_repository.g.dart';

@Riverpod(keepAlive: true)
class PlayerRepository extends _$PlayerRepository {
  MyAudioHandler get _audioHandler =>
      ref.watch(audioServiceProvider).requireValue;

  @override
  EpisodePlayerState build() {
    AudioProcessingState? previousProcessingState;
    _audioHandler.playbackState.listen(
      (PlaybackState playbackState) {
        state = state.copyWith(
          playing: playbackState.playing,
          processingState: playbackState.processingState,
          progress: playbackState.updatePosition,
          buffered: playbackState.bufferedPosition,
        );

        if (playbackState.processingState == AudioProcessingState.completed &&
            previousProcessingState != AudioProcessingState.completed) {
          _onEpisodeCompleted();
        }
        previousProcessingState = playbackState.processingState;
      },
    );

    _audioHandler.mediaItem.listen((item) {
      state = state.copyWith(
        total: item?.duration ?? Duration.zero,
      );
    });

    Timer timer = Timer.periodic(Duration(seconds: 30), (timer) {
      if (state.playing) {
        ref.read(allEpisodesProvider.notifier).updateProgress(
              state.currentEpisode!.episodeId,
              state.progress.inMilliseconds,
              state.total.inMilliseconds,
            );
      }
    });

    ref.onDispose(() {
      timer.cancel();
    });

    return EpisodePlayerState(
      playing: false,
      processingState: AudioProcessingState.idle,
      progress: Duration.zero,
      buffered: Duration.zero,
      total: Duration.zero,
    );
  }

  Future<void> _onEpisodeCompleted() async {
    final episode = state.currentEpisode;
    if (episode == null) return;

    ref.read(analyticsProvider).logEpisodeComplete(episode);

    if (!ref.read(downloadSettingsProvider).autoDeleteAfterPlayed) return;
    if (episode.downloadedPath == null) return;

    await ref.read(downloadRepositoryProvider).deleteDownload(episode);
  }

  Future<void> play() async {
    await _audioHandler.play();
  }

  Future<void> pause() async {
    await _audioHandler.pause();
  }

  Future<void> stop() async {
    await _audioHandler.stop();
  }

  void rewind() {
    final position = _audioHandler.customRewind();

    updateProgress(position);
  }

  void fastForward() {
    final position = _audioHandler.customFastForward();

    updateProgress(position);
  }

  void seek(Duration? position) {
    _audioHandler.seek(position ?? const Duration());

    if (position != null) {
      updateProgress(position);
    }
  }

  void skipToPrevious() async {
    if (state.episodes.isNotEmpty) {
      final currentIndex = state.episodes.indexWhere(
          (episode) => episode.episodeId == state.currentEpisode?.episodeId);

      if (currentIndex > 0 && currentIndex < state.episodes.length) {
        await stop();

        setAudioSource(state.episodes[currentIndex - 1]);
      }
    }
  }

  void skipToNext() async {
    final currentIndex = state.episodes.indexWhere(
        (episode) => episode.episodeId == state.currentEpisode?.episodeId);

    if (currentIndex >= 0 && currentIndex < state.episodes.length - 1) {
      await stop();

      setAudioSource(state.episodes[currentIndex + 1]);
    }
  }

  void updateProgress(Duration position) {
    ref.read(allEpisodesProvider.notifier).updateProgress(
          state.currentEpisode!.episodeId,
          position.inMilliseconds,
          state.total.inMilliseconds,
        );
  }

  /// Called when the download of [episodeId] completes. If that episode is
  /// playing, it continues from the file, so it no longer depends on the
  /// connection.
  Future<void> onEpisodeDownloaded(int episodeId, String path) async {
    final current = state.currentEpisode;
    if (current == null || current.episodeId != episodeId) return;

    state = state.copyWith(
      currentEpisode: current.copyWith(downloadedPath: path),
    );
    await _audioHandler.replaceSource(AudioSource.file(path));
  }

  void setEpisodes(List<Episode> episodes) {
    state = state.copyWith(
      episodes: episodes,
    );
  }

  Future<void> setAudioSource(Episode currentEpisode) async {
    state = state.copyWith(
      currentEpisode: currentEpisode,
    );

    // update episode's timestamp
    final episodes = ref.read(allEpisodesProvider.notifier);
    await episodes.updateTimestamp(currentEpisode.episodeId);

    // The caller's copy can be stale: skipToNext()/skipToPrevious() use the
    // list captured when playback started, so an episode downloaded since
    // then would be streamed instead of played from the file. Use the stored
    // episode for the current download path and progress.
    final objectBox = await ref.read(objectBoxProvider.future);
    final stored =
        await episodes.getSingleEpisode(objectBox, currentEpisode.episodeId);
    if (stored != null) {
      currentEpisode = stored;
      state = state.copyWith(currentEpisode: stored);
    }

    final apiProvider = ref.read(apiRepositoryProvider);
    final item = MediaLibrary.episodeMediaItem(
      currentEpisode,
      // The player's artwork is downloaded by audio_service itself, so the
      // https URL works here.
      artworkUri: (path) => Uri.parse(apiProvider.getImagePath(path)),
    );

    final localPath = currentEpisode.downloadedPath;
    final hasLocal = localPath != null && File(localPath).existsSync();

    AudioSource source = hasLocal
        ? AudioSource.file(localPath)
        : AudioSource.uri(
            Uri.parse(currentEpisode.getEpisodeUrl),
            headers: apiProvider.getHeaders(),
          );

    final loaded = await _audioHandler.setAudioSource(
      source,
      item,
      currentEpisode.progress > 0
          ? Duration(milliseconds: currentEpisode.progress)
          : Duration.zero,
      playWhenReady: true,
    );
    // On failure the handler has told the UI, which offers a retry.
    if (!loaded) return;

    // With downloads enabled, download the episode while it streams, so a
    // lost connection doesn't stop it: playback switches to the file once
    // the download completes (see onEpisodeDownloaded).
    if (!hasLocal && ref.read(downloadSettingsProvider).downloadsEnabled) {
      final downloads = ref.read(downloadRepositoryProvider);
      if (!await downloads.isDownloading(currentEpisode.episodeId)) {
        unawaited(downloads
            .downloadEpisode(currentEpisode, auto: true)
            .catchError((Object e, StackTrace st) {
          logger.e('Could not start the download', error: e, stackTrace: st);
        }));
      }
    }

    ref
        .read(analyticsProvider)
        .logEpisodePlay(currentEpisode, fromDownload: hasLocal);
  }
}

/// The id of the episode in the player, or null when there is none. Lists
/// watch this rather than the player state, which changes during playback.
@riverpod
int? currentEpisodeId(Ref ref) =>
    ref.watch(playerRepositoryProvider).currentEpisode?.episodeId;
