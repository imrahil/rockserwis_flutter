import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:rockserwis_podcaster/utils/audio_handler.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const audioSessionChannel = MethodChannel('com.ryanheise.audio_session');
  late FakeJustAudioPlatform platform;
  late MyAudioHandler handler;
  late List<PlayerException> errors;
  late StreamSubscription<PlayerException> errorsSubscription;

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(audioSessionChannel, (_) async => null);
    platform = FakeJustAudioPlatform();
    JustAudioPlatform.instance = platform;
    handler = MyAudioHandler();
    errors = [];
    errorsSubscription = handler.playbackErrors.listen(errors.add);
  });

  tearDown(() async {
    await errorsSubscription.cancel();
    await handler.stop();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(audioSessionChannel, null);
  });

  AudioSource source(String name) =>
      AudioSource.uri(Uri.parse('https://example.test/$name.mp3'));

  MediaItem item(String name) => MediaItem(id: 'episode:$name', title: name);

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  /// Waits until the media session reports [name] as playing.
  Future<void> untilPlaying(String name) => handler.playbackState
      .firstWhere(
        (state) =>
            state.playing &&
            state.processingState == AudioProcessingState.ready &&
            handler.mediaItem.value?.id == 'episode:$name',
      )
      .timeout(const Duration(seconds: 5));

  Future<bool> play(String name) => handler.setAudioSource(
        source(name),
        item(name),
        Duration.zero,
        playWhenReady: true,
      );

  test('plays an episode', () async {
    expect(await play('a'), isTrue);
    await untilPlaying('a');

    expect(platform.loads, ['a']);
    expect(errors, isEmpty);
  });

  // Android Auto stayed on "Getting your selection" and then showed an
  // error: requesting playback before loading made just_audio load the
  // episode twice, and the aborted first load was handled as an error,
  // which paused playback.
  test('plays an episode picked after playback was stopped', () async {
    await play('a');
    await untilPlaying('a');
    await handler.stop();
    platform.loads.clear();

    final playing = untilPlaying('b');
    expect(await play('b'), isTrue);
    await playing;

    expect(platform.loads, ['b']);
    expect(platform.aborted, 0);
    expect(errors, isEmpty);
  });

  test('the media session reports connecting, then playing', () async {
    await play('a');
    await untilPlaying('a');
    handler.pause();
    await settle();
    platform.slowLoads = true;

    final states = <PlaybackState>[];
    final subscription = handler.playbackState.skip(1).listen(states.add);
    final loaded = play('b');
    await settle();
    expect(handler.playbackState.value.processingState,
        AudioProcessingState.loading);
    expect(handler.playbackState.value.playing, isTrue);

    platform.finishLoads();
    await loaded;
    await untilPlaying('b');
    await subscription.cancel();

    // Never paused or stopped in between, which would keep Android Auto
    // from opening its player.
    expect(states.every((state) => state.playing), isTrue);
    expect(
      states.map((state) => state.processingState).toSet(),
      {AudioProcessingState.loading, AudioProcessingState.ready},
    );
  });

  test('another episode picked while one loads is played', () async {
    platform.slowLoads = true;

    final first = play('a');
    await settle();
    final second = play('b');
    await settle();
    platform.finishLoads();

    expect(await first, isFalse);
    expect(await second, isTrue);
    await untilPlaying('b');
    expect(errors, isEmpty);
  });

  test('pausing while an episode loads keeps it paused', () async {
    platform.slowLoads = true;

    final loaded = play('a');
    await settle();
    await handler.pause();
    expect(handler.playbackState.value.playing, isFalse);
    platform.finishLoads();
    expect(await loaded, isTrue);
    await settle();

    expect(handler.playbackState.value.playing, isFalse);
    expect(
      handler.playbackState.value.processingState,
      AudioProcessingState.ready,
    );
  });

  test('a failed load is reported and not played', () async {
    expect(await play('error'), isFalse);
    await settle();

    expect(errors.map((e) => e.code), [500]);
    expect(handler.playbackState.value.playing, isFalse);
  });
}

/// Stands in for just_audio's native players.
class FakeJustAudioPlatform extends JustAudioPlatform {
  /// The names of the episodes loaded, in order.
  final loads = <String>[];

  /// How many loads were aborted by another load.
  int aborted = 0;

  /// Whether loads wait for [finishLoads].
  bool slowLoads = false;
  Completer<void> _loadGate = Completer();

  final _players = <String, FakePlayer>{};

  void finishLoads() {
    slowLoads = false;
    if (!_loadGate.isCompleted) _loadGate.complete();
  }

  Future<void> _loadDone() async {
    if (!slowLoads) return;
    if (_loadGate.isCompleted) _loadGate = Completer();
    await _loadGate.future;
  }

  @override
  Future<AudioPlayerPlatform> init(InitRequest request) async =>
      _players[request.id] = FakePlayer(request.id, this);

  @override
  Future<DisposePlayerResponse> disposePlayer(
    DisposePlayerRequest request,
  ) async {
    _players.remove(request.id)?.close();
    return DisposePlayerResponse();
  }

  @override
  Future<DisposeAllPlayersResponse> disposeAllPlayers(
    DisposeAllPlayersRequest request,
  ) async {
    for (final player in _players.values) {
      player.close();
    }
    _players.clear();
    return DisposeAllPlayersResponse();
  }
}

/// Like just_audio's Android player: a load started while another one is
/// loading aborts that one with error 10000000, which is also reported
/// through the playback events.
class FakePlayer extends AudioPlayerPlatform {
  FakePlayer(super.id, this.platform);

  final FakeJustAudioPlatform platform;
  final _events = StreamController<PlaybackEventMessage>.broadcast();
  var _state = ProcessingStateMessage.idle;
  int? _errorCode;
  String? _errorMessage;
  Duration? _duration;
  Object? _currentLoad;
  Completer<void>? _playing;

  @override
  Stream<PlaybackEventMessage> get playbackEventMessageStream =>
      _events.stream;

  @override
  Stream<PlayerDataMessage> get playerDataMessageStream =>
      const Stream.empty();

  void _broadcast() {
    if (_events.isClosed) return;
    _events.add(PlaybackEventMessage(
      processingState: _state,
      updateTime: DateTime.now(),
      updatePosition: Duration.zero,
      bufferedPosition: Duration.zero,
      duration: _duration,
      icyMetadata: null,
      currentIndex: 0,
      androidAudioSessionId: null,
      errorCode: _errorCode,
      errorMessage: _errorMessage,
    ));
  }

  PlatformException _error(int code, String message, {bool idle = true}) {
    _errorCode = code;
    _errorMessage = message;
    if (idle) _state = ProcessingStateMessage.idle;
    _broadcast();
    return PlatformException(code: '$code', message: message);
  }

  @override
  Future<LoadResponse> load(LoadRequest request) async {
    if (_state == ProcessingStateMessage.loading) {
      platform.aborted++;
      _error(10000000, 'Connection aborted', idle: false);
    }
    final load = _currentLoad = Object();
    final playlist =
        request.audioSourceMessage as ConcatenatingAudioSourceMessage;
    final uri = (playlist.children.first as UriAudioSourceMessage).uri;
    final name = Uri.parse(uri).pathSegments.last.replaceAll('.mp3', '');
    platform.loads.add(name);

    _state = ProcessingStateMessage.loading;
    _errorCode = null;
    _errorMessage = null;
    _broadcast();

    await platform._loadDone();
    if (!identical(load, _currentLoad)) {
      throw PlatformException(code: '10000000', message: 'Connection aborted');
    }
    if (name == 'error') throw _error(500, 'Unknown error');

    _duration = const Duration(minutes: 30);
    _state = ProcessingStateMessage.ready;
    _broadcast();
    return LoadResponse(duration: _duration);
  }

  @override
  Future<PlayResponse> play(PlayRequest request) async {
    final playing = _playing ??= Completer();
    await playing.future;
    return PlayResponse();
  }

  @override
  Future<PauseResponse> pause(PauseRequest request) async {
    _playing?.complete();
    _playing = null;
    _broadcast();
    return PauseResponse();
  }

  @override
  Future<SeekResponse> seek(SeekRequest request) async => SeekResponse();

  @override
  Future<SetVolumeResponse> setVolume(SetVolumeRequest request) async =>
      SetVolumeResponse();

  @override
  Future<SetSpeedResponse> setSpeed(SetSpeedRequest request) async =>
      SetSpeedResponse();

  @override
  Future<SetPitchResponse> setPitch(SetPitchRequest request) async =>
      SetPitchResponse();

  @override
  Future<SetSkipSilenceResponse> setSkipSilence(
    SetSkipSilenceRequest request,
  ) async =>
      SetSkipSilenceResponse();

  @override
  Future<SetLoopModeResponse> setLoopMode(SetLoopModeRequest request) async =>
      SetLoopModeResponse();

  @override
  Future<SetShuffleModeResponse> setShuffleMode(
    SetShuffleModeRequest request,
  ) async =>
      SetShuffleModeResponse();

  @override
  Future<SetShuffleOrderResponse> setShuffleOrder(
    SetShuffleOrderRequest request,
  ) async =>
      SetShuffleOrderResponse();

  @override
  Future<SetAndroidAudioAttributesResponse> setAndroidAudioAttributes(
    SetAndroidAudioAttributesRequest request,
  ) async =>
      SetAndroidAudioAttributesResponse();

  @override
  Future<SetAutomaticallyWaitsToMinimizeStallingResponse>
      setAutomaticallyWaitsToMinimizeStalling(
    SetAutomaticallyWaitsToMinimizeStallingRequest request,
  ) async =>
          SetAutomaticallyWaitsToMinimizeStallingResponse();

  @override
  Future<DisposeResponse> dispose(DisposeRequest request) async {
    close();
    return DisposeResponse();
  }

  void close() {
    _playing?.complete();
    _playing = null;
    _events.close();
  }
}
