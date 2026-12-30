import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import 'package:rockserwis_podcaster/utils/logger.dart';
import 'package:rockserwis_podcaster/utils/media_library.dart';

class MyAudioHandler extends BaseAudioHandler with SeekHandler {
  /// How long the media session (and its foreground service) is kept alive
  /// while playback is paused or finished.
  ///
  /// Android 17 only lets apps play audio from the background while they hold
  /// a media playback foreground service that was started while the app was
  /// visible (or from a notification / media button). The service is
  /// therefore kept in the foreground across pauses so playback can be resumed
  /// from any controller, and is released after this timeout, as recommended
  /// by https://developer.android.com/about/versions/17/changes/bg-audio
  static const idleTimeout = Duration(minutes: 10);

  // Send request headers (the session cookie) natively instead of through
  // just_audio's local Dart HTTP proxy. The proxy only handles HttpException,
  // so any SocketException while streaming (lost connection, failed DNS
  // lookup) escaped as an uncaught async error. Natively, network failures are
  // reported through the player's error stream instead.
  //
  // Buffer up to 15 minutes ahead when streaming (the default is under a
  // minute), so a short loss of connection doesn't stop playback.
  late final _player = AudioPlayer(
    useProxyForRequestHeaders: false,
    audioPipeline: AudioPipeline(androidAudioEffects: [_loudnessEnhancer]),
    // Audio focus is requested by [_requestAudioFocus] instead.
    handleAudioSessionActivation: false,
    audioLoadConfiguration: const AudioLoadConfiguration(
      androidLoadControl: AndroidLoadControl(
        minBufferDuration: Duration(minutes: 10),
        maxBufferDuration: Duration(minutes: 15),
        // Let the durations above, not the default size limit (about 13 MB),
        // decide how much is buffered.
        prioritizeTimeOverSizeThresholds: true,
      ),
      darwinLoadControl: DarwinLoadControl(
        preferredForwardBufferDuration: Duration(minutes: 15),
      ),
    ),
  );

  /// Makes episodes louder, see [setVolumeBoost]. Disabled by default.
  final _loudnessEnhancer = AndroidLoudnessEnhancer();

  Timer? _idleTimer;

  late MediaItem localMediaItem;

  /// What Android Auto can browse and play. Set by mediaLibraryProvider once
  /// the database is open; until then requests wait, see [_waitForLibrary].
  MediaLibrary? get mediaLibrary => _mediaLibrary;
  MediaLibrary? _mediaLibrary;
  set mediaLibrary(MediaLibrary? library) {
    _mediaLibrary = library;
    if (library == null) {
      if (_libraryReady.isCompleted) _libraryReady = Completer();
    } else if (!_libraryReady.isCompleted) {
      _libraryReady.complete();
    }
  }

  /// Completes once [mediaLibrary] is set.
  Completer<void> _libraryReady = Completer();

  /// How long requests wait for [mediaLibrary], in case it fails to load.
  final Duration _libraryTimeout;

  /// Whether an episode has been loaded since the app started. Set before the
  /// source is loaded, so a source that fails to load is not retried by
  /// [play] over and over.
  bool _sourceRequested = false;

  /// The last loaded source, kept so playback can be retried after an error.
  AudioSource? _source;

  /// Where to resume [_source] from when it is reloaded by [play].
  Duration _resumePosition = Duration.zero;

  /// Whether playback stopped because of an error (e.g. the connection was
  /// lost) and that error has been reported.
  bool _failed = false;

  /// Whether the next [play] has to load [_source] instead of resuming: after
  /// an error the platform player has to be prepared again, and after
  /// [replaceSource] while nothing was loaded, the new source isn't loaded
  /// yet.
  bool _needsReload = false;

  /// Whether an episode is being loaded to be played: until it plays, the
  /// media session reports it as starting to play (connecting / buffering)
  /// instead of paused, see [_loadAndPlay].
  bool _startingPlayback = false;

  /// The error code just_audio reports when a load is aborted because another
  /// one replaced it (its `PlayerInterruptedException` code). It also arrives
  /// through the player's error stream, but isn't a playback error.
  static const _abortedErrorCode = 10000000;

  /// How often, and how long apart, audio focus is requested before giving up.
  static const _focusAttempts = 3;
  static const _focusRetryDelay = Duration(milliseconds: 300);

  /// Requests (true) or gives up (false) audio focus. Returns whether that
  /// succeeded. Replaced in tests.
  final Future<bool> Function(bool active) _setSessionActive;

  static Future<bool> _setAudioSessionActive(bool active) async =>
      (await AudioSession.instance).setActive(active);

  /// Changes each time playback is requested, paused or stopped, so a request
  /// still waiting for audio focus can tell that it is out of date.
  int _playRequest = 0;

  final _playbackErrors = StreamController<PlayerException>.broadcast();

  /// Emits once each time playback stops because of an error, so the UI can
  /// tell the user and offer a retry.
  Stream<PlayerException> get playbackErrors => _playbackErrors.stream;

  /// Whether the current source is streamed over the network, as opposed to
  /// a downloaded file.
  bool get isStreaming {
    final source = _source;
    return source is UriAudioSource && source.uri.scheme.startsWith('http');
  }

  MyAudioHandler({
    Future<bool> Function(bool active)? setSessionActive,
    Duration libraryTimeout = const Duration(seconds: 10),
  })  : _setSessionActive = setSessionActive ?? _setAudioSessionActive,
        _libraryTimeout = libraryTimeout {
    _player.playbackEventStream.listen((_) => _broadcastState());
    // just_audio reports a play request through `playing` right away, before
    // any playback event: publish it at once, so controllers such as Android
    // Auto see playback starting instead of a paused episode.
    _player.playingStream.listen((_) => _broadcastState());

    _player.playerStateStream.listen(_updateIdleTimer);

    _player.errorStream.listen(_onPlaybackError);

    _player.positionStream.listen((updatePosition) {
      playbackState.add(
        playbackState.value.copyWith(updatePosition: updatePosition),
      );
    });

    _player.bufferedPositionStream.listen((bufferedPosition) {
      playbackState.add(
        playbackState.value.copyWith(bufferedPosition: bufferedPosition),
      );
    });

    _player.durationStream.listen((duration) {
      final item = mediaItem.value?.copyWith(duration: duration);
      mediaItem.add(item);
      if (item != null && queue.value.isNotEmpty) queue.add([item]);
    });
  }

  /// Publishes the player's state to the media session (notification,
  /// Android Auto, lock screen, the app's own UI).
  void _broadcastState() {
    final playing = _player.playing || _startingPlayback;
    var processingState = const {
      ProcessingState.idle: AudioProcessingState.idle,
      ProcessingState.loading: AudioProcessingState.loading,
      ProcessingState.buffering: AudioProcessingState.buffering,
      ProcessingState.ready: AudioProcessingState.ready,
      ProcessingState.completed: AudioProcessingState.completed,
    }[_player.processingState]!;
    // While an episode is loaded to be played, the player can still report
    // the previous episode's state, or the new one as ready but paused. The
    // media session shows it as connecting until it plays, so that Android
    // Auto opens its player instead of seeing a paused or stopped episode.
    if (_startingPlayback &&
        processingState != AudioProcessingState.buffering) {
      processingState = AudioProcessingState.loading;
    }

    playbackState.add(playbackState.value.copyWith(
      controls: [
        MediaControl.rewind,
        if (playing) MediaControl.pause else MediaControl.play,
        MediaControl.stop,
        MediaControl.fastForward,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
      },
      androidCompactActionIndices: const [0, 1, 3],
      processingState: processingState,
      playing: playing,
      updatePosition: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
      // The queue holds just the current episode (see setAudioSource).
      // Android Auto uses this index to find the playing item (and to show
      // its "Now playing" button), so it must never point outside the queue,
      // as it did when no queue was published.
      queueIndex: queue.value.isEmpty ? null : 0,
    ));
  }

  /// Returns [mediaLibrary], waiting for it while the app starts, or null if
  /// it doesn't load in time.
  ///
  /// When Android Auto starts the app, its first requests can arrive before
  /// the database is open. Answering them at once showed an empty list, or
  /// ignored the episode that was picked.
  Future<MediaLibrary?> _waitForLibrary() async {
    if (_mediaLibrary == null) {
      await _libraryReady.future.timeout(_libraryTimeout, onTimeout: () {
        logger.w('The media library was not ready in $_libraryTimeout');
      });
    }
    return _mediaLibrary;
  }

  /// Like [_waitForLibrary], for a request to play something. Returns null
  /// too if playback was paused, stopped or requested again while waiting.
  Future<MediaLibrary?> _waitForLibraryToPlay() async {
    if (_mediaLibrary != null) return _mediaLibrary;
    final request = ++_playRequest;
    final library = await _waitForLibrary();
    return request == _playRequest ? library : null;
  }

  @override
  Future<void> play() async {
    // Nothing loaded yet, e.g. the app was started in the background by
    // Android Auto or by the system's media resumption controls: resume the
    // last played episode instead of doing nothing.
    if (!_sourceRequested) {
      final library = await _waitForLibraryToPlay();
      // Nothing can be resumed, or this request is out of date.
      if (library == null) return;
      if (await library.playLastPlayed()) return;
    }
    final source = _source;
    if (_needsReload && source != null) {
      await _loadAndPlay(source, _resumePosition);
      return;
    }

    if (_player.playing) return;

    // Report playback before requesting audio focus: that starts the
    // foreground service, without which Android refuses focus to an app in
    // the background.
    final request = ++_playRequest;
    _startingPlayback = true;
    _broadcastState();
    final focused = await _requestAudioFocus();
    if (request != _playRequest) return;

    // Reports `playing` at once, before the flag below is cleared.
    final playback = focused ? _player.play() : null;
    _startingPlayback = false;
    _broadcastState();
    await playback;
  }

  /// Asks Android for audio focus, which makes other apps (e.g. Spotify) stop
  /// playing. Returns false if it was refused: playback must not start then.
  ///
  /// Android refuses focus to an app in the background until its foreground
  /// service runs, and during calls. That service has only just been started
  /// when Android Auto starts playback, so try a few times.
  ///
  /// just_audio could request focus itself, but audio_session remembers a
  /// refused request as if it had been granted. The next attempt then played
  /// without focus: at the same time as Spotify, which kept Android Auto's
  /// player. Giving focus up after a refusal makes it forget the request.
  Future<bool> _requestAudioFocus() async {
    for (var attempt = 1; attempt <= _focusAttempts; attempt++) {
      if (await _setSessionActive(true)) return true;
      await _setSessionActive(false);
      logger.w('Audio focus refused (attempt $attempt of $_focusAttempts)');
      if (attempt < _focusAttempts) await Future.delayed(_focusRetryDelay);
    }
    return false;
  }

  @override
  Future<List<MediaItem>> getChildren(String parentMediaId,
          [Map<String, dynamic>? options]) async =>
      await (await _waitForLibrary())?.getChildren(parentMediaId) ?? const [];

  @override
  Future<MediaItem?> getMediaItem(String mediaId) async =>
      (await _waitForLibrary())?.getMediaItem(mediaId);

  @override
  Future<void> playFromMediaId(String mediaId,
      [Map<String, dynamic>? extras]) async {
    await (await _waitForLibraryToPlay())?.playFromMediaId(mediaId);
  }

  @override
  Future<void> playFromSearch(String query,
      [Map<String, dynamic>? extras]) async {
    await (await _waitForLibraryToPlay())?.playFromSearch(query);
  }

  @override
  Future<void> pause() async {
    _playRequest++;
    if (_startingPlayback) {
      // Paused while loading: don't play once loaded. The player itself
      // isn't playing yet, so it reports no change: publish it here.
      _startingPlayback = false;
      _broadcastState();
    }
    await _player.pause();
  }

  @override
  Future<void> stop() async {
    _cancelIdleTimer();
    _playRequest++;
    _startingPlayback = false;
    // Moving to the idle state makes audio_service stop its foreground service.
    await _player.stop();
  }

  void _updateIdleTimer(PlayerState state) {
    final inactive = state.processingState == ProcessingState.completed ||
        (!state.playing && state.processingState == ProcessingState.ready);

    if (!inactive) {
      _cancelIdleTimer();
    } else {
      _idleTimer ??= Timer(idleTimeout, _onIdleTimeout);
    }
  }

  void _cancelIdleTimer() {
    _idleTimer?.cancel();
    _idleTimer = null;
  }

  Future<void> _onIdleTimeout() async {
    _idleTimer = null;
    logger.d('Playback inactive for $idleTimeout, releasing media session');

    if (_player.processingState == ProcessingState.completed) {
      // just_audio keeps `playing` true after completion. Pause and rewind so
      // a later play() starts the episode again instead of completing at once.
      await _player.pause();
      await _player.seek(Duration.zero);
    }
    // The audio source is kept, so play() later reloads it and resumes from
    // the current position. That play() comes from the UI, the notification
    // or a media button, so the foreground service may be started again.
    await stop();
  }

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  /// Plays episodes [decibels] louder than they were published; 0 turns the
  /// boost off. Applies at once to the playing episode, and to later ones.
  Future<void> setVolumeBoost(double decibels) async {
    try {
      await _loudnessEnhancer.setTargetGain(decibels);
      await _loudnessEnhancer.setEnabled(decibels > 0);
      logger.i('Volume boost set to $decibels dB');
    } catch (e, st) {
      // Playing at the published volume is better than not playing.
      logger.e('Could not set the volume boost', error: e, stackTrace: st);
    }
  }

  Duration customRewind() {
    final currentPosition = _player.position;

    var newPosition = currentPosition - const Duration(seconds: 30);
    newPosition = newPosition.isNegative ? Duration.zero : newPosition;
    _player.seek(newPosition);

    return newPosition;
  }

  Duration customFastForward() {
    final currentPosition = _player.position;
    final newPosition = currentPosition + const Duration(seconds: 30);
    _player.seek(newPosition);

    return newPosition;
  }

  /// Loads [source] for [item], and with [playWhenReady] plays it once
  /// loaded (see [_loadAndPlay]). Returns whether it loaded; if it failed
  /// because of an error, [playbackErrors] has reported it.
  Future<bool> setAudioSource(
    AudioSource source,
    MediaItem item,
    Duration initialPosition, {
    bool playWhenReady = false,
  }) async {
    _sourceRequested = true;
    _source = source;
    mediaItem.add(item);
    queue.add([item]);

    if (playWhenReady) return _loadAndPlay(source, initialPosition);
    _startingPlayback = false;
    return _load(source, initialPosition);
  }

  /// Loads [source] and plays it. Returns whether it loaded.
  ///
  /// Playback is requested only once the source has loaded. Requesting it
  /// before makes just_audio load the source twice when its platform player
  /// isn't active (after stop(), an error or on a cold start): the second
  /// load aborts the first, which reports a "Connection aborted" error, and
  /// playback never starts. Android Auto then stays on "Getting your
  /// selection" and shows an error.
  ///
  /// Meanwhile the media session reports the episode as connecting and
  /// playing (see [_broadcastState]), not as paused, so that Android Auto
  /// opens its player.
  Future<bool> _loadAndPlay(AudioSource source, Duration position) async {
    _playRequest++;
    _startingPlayback = true;
    _broadcastState();

    final loaded = await _load(source, position);
    // Another episode was loaded meanwhile and is started by its own call,
    // or playback was paused, stopped or failed while this one loaded.
    if (!identical(source, _source) || !_startingPlayback) return loaded;

    final focused = loaded && await _requestAudioFocus();
    // The same can have happened while waiting for audio focus.
    if (!identical(source, _source) || !_startingPlayback) return loaded;

    if (focused) {
      // play() completes only when playback pauses, so don't wait for it.
      // It reports `playing` at once, before the flag below is cleared.
      unawaited(_player.play().catchError((Object e, StackTrace st) {
        logger.e('Could not start playback', error: e, stackTrace: st);
      }));
    }
    _startingPlayback = false;
    _broadcastState();
    return loaded;
  }

  /// Replaces the current source with [source] for the same episode (its
  /// download finished while it was streaming), keeping the position and
  /// whether it is playing.
  Future<void> replaceSource(AudioSource source) async {
    if (_source == null) return;
    // Nothing more to play; replacing the source would only restart it.
    if (_player.processingState == ProcessingState.completed) return;

    _source = source;
    final idle = _player.processingState == ProcessingState.idle;
    if (!_startingPlayback && (_needsReload || idle)) {
      // Nothing is loaded (after an error or stop()): the next play() loads
      // the new source from where playback stopped.
      if (!_needsReload) _resumePosition = _player.position;
      _needsReload = true;
      return;
    }

    final loaded = await _load(source, _player.position);
    if (!identical(source, _source)) return;
    // Also play if the streamed source was still loading to be played: this
    // load interrupted that one, so it is played from here.
    final starting = _startingPlayback;
    final focused = !loaded || !starting || await _requestAudioFocus();
    if (!identical(source, _source)) return;
    if (loaded && focused && (_player.playing || _startingPlayback)) {
      // play() completes only when playback pauses, so don't wait for it.
      unawaited(_player.play());
    }
    if (_startingPlayback) {
      _startingPlayback = false;
      _broadcastState();
    }
  }

  Future<bool> _load(AudioSource source, Duration initialPosition) async {
    _failed = false;
    _needsReload = false;
    _resumePosition = initialPosition;
    try {
      await _player.setAudioSource(source, initialPosition: initialPosition);
      return true;
    } on PlayerException catch (e) {
      // Skip if another episode was loaded meanwhile: it reports its own errors.
      if (identical(source, _source)) _onPlaybackError(e);
    } on PlayerInterruptedException catch (e) {
      // Another load or stop() interrupted this one: not an error.
      logger.d('PlayerInterruptedException: ${e.message}');
    } catch (e, st) {
      logger.e('Could not load the audio source', error: e, stackTrace: st);
    }
    return false;
  }

  void _onPlaybackError(PlayerException error) {
    if (error.code == _abortedErrorCode) {
      // A load was replaced by a newer one, e.g. another episode was picked
      // while one was still loading: not an error. Pausing here would stop
      // the newer episode.
      logger.d('Load aborted: ${error.message}');
      return;
    }
    logger.w('Playback error ${error.code}: ${error.message}');
    // A failed load reports the same error through the error stream and the
    // setAudioSource() call: only tell the UI once.
    if (_failed) return;
    _failed = true;
    _needsReload = true;
    if (_player.position > Duration.zero) _resumePosition = _player.position;
    // Show the play button instead of a player stuck "playing" nothing.
    _startingPlayback = false;
    _player.pause().catchError((Object _) {});
    _broadcastState();
    _playbackErrors.add(error);
  }
}
