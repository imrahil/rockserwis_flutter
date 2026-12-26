import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:rockserwis_podcaster/api/api.dart';
import 'package:rockserwis_podcaster/components/continue_listening.dart';
import 'package:rockserwis_podcaster/components/player_central_button.dart';
import 'package:rockserwis_podcaster/models/episode.dart';
import 'package:rockserwis_podcaster/models/player_state.dart';
import 'package:rockserwis_podcaster/models/podcast.dart';
import 'package:rockserwis_podcaster/providers/episode_repository.dart';
import 'package:rockserwis_podcaster/providers/player_repository.dart';
import 'package:rockserwis_podcaster/providers/podcast_repository.dart';
import 'package:rockserwis_podcaster/utils/shared_preferences_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late ProviderContainer container;
  late ValueNotifier<bool> onScreen;

  Future<void> pumpList(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWith((ref) => preferences),
        apiRepositoryProvider.overrideWith(
          (ref) => ApiRepository(
            client: http.Client(),
            sharedPreferences: preferences,
          ),
        ),
        allEpisodesProvider.overrideWith(_FakeEpisodes.new),
        allPodcastsProvider.overrideWith(_FakePodcasts.new),
        playerRepositoryProvider.overrideWith(_FakePlayer.new),
      ],
    );
    addTearDown(container.dispose);
    onScreen = ValueNotifier(true);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: ValueListenableBuilder(
              valueListenable: onScreen,
              builder: (context, enabled, child) =>
                  TickerMode(enabled: enabled, child: child!),
              child: const ContinueListening(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// The titles of the cards, from left to right.
  List<String> cards(WidgetTester tester) {
    final titles = find.textContaining('Episode');
    final byPosition = {
      for (final element in titles.evaluate())
        tester.getTopLeft(find.byWidget(element.widget)).dx:
            (element.widget as Text).data!,
    };
    return [for (final x in byPosition.keys.toList()..sort()) byPosition[x]!];
  }

  testWidgets('a played card stays in place and can be paused', (tester) async {
    await pumpList(tester);
    expect(cards(tester), ['Episode 1', 'Episode 2', 'Episode 3']);
    expect(find.byType(CentralButton), findsNothing);

    await tester.tap(find.text('Episode 2'));
    await settle(tester);

    expect(cards(tester), ['Episode 1', 'Episode 2', 'Episode 3']);
    expect(find.byTooltip('Pause'), findsOneWidget);

    await tester.tap(find.byTooltip('Pause'));
    await settle(tester);
    expect(container.read(playerRepositoryProvider).playing, isFalse);
    expect(find.byTooltip('Play'), findsOneWidget);
    expect(cards(tester), ['Episode 1', 'Episode 2', 'Episode 3']);
  });

  testWidgets('the card follows the player until it is played',
      (tester) async {
    await pumpList(tester);
    await tester.tap(find.text('Episode 2'));
    await settle(tester);

    final player =
        container.read(playerRepositoryProvider.notifier) as _FakePlayer;
    player.moveTo(const Duration(minutes: 40));
    await settle(tester);
    expect(find.textContaining('20 min left'), findsOneWidget);

    // Saved as finished: no longer an unfinished episode, but still shown.
    player.moveTo(const Duration(minutes: 60));
    (container.read(allEpisodesProvider.notifier) as _FakeEpisodes)
        .change(2, (e) => e.copyWith(progress: e.total));
    await settle(tester);
    expect(cards(tester), ['Episode 1', 'Episode 2', 'Episode 3']);
    expect(find.textContaining('Played'), findsOneWidget);
  });

  testWidgets('is sorted again after being out of sight', (tester) async {
    await pumpList(tester);
    await tester.tap(find.text('Episode 2'));
    await settle(tester);

    onScreen.value = false;
    await settle(tester);
    onScreen.value = true;
    await settle(tester);
    expect(cards(tester), ['Episode 2', 'Episode 1', 'Episode 3']);
  });

  testWidgets('is sorted again when the podcasts are refreshed',
      (tester) async {
    await pumpList(tester);
    await tester.tap(find.text('Episode 3'));
    await settle(tester);
    expect(cards(tester), ['Episode 1', 'Episode 2', 'Episode 3']);

    await container.refresh(allPodcastsProvider.future);
    await settle(tester);
    expect(cards(tester), ['Episode 3', 'Episode 1', 'Episode 2']);
  });

  testWidgets('clearing the history removes the cards', (tester) async {
    await pumpList(tester);
    final episodes =
        container.read(allEpisodesProvider.notifier) as _FakeEpisodes;
    for (final id in [1, 2, 3]) {
      episodes.change(id, (e) => e.copyWith(updatedAt: DateTime.utc(2000)));
    }
    await settle(tester);
    expect(cards(tester), isEmpty);
  });
}

class _FakeEpisodes extends AllEpisodes {
  @override
  Future<List<Episode>> build() async => [
        for (final id in [1, 2, 3])
          Episode(
            episodeId: id,
            name: 'Episode $id',
            date: DateTime(2026, 1, id),
            hasPodcast: true,
            progress: const Duration(minutes: 10).inMilliseconds,
            total: const Duration(minutes: 60).inMilliseconds,
            // Episode 1 was played last.
            updatedAt: DateTime(2026, 6, 10 - id),
          ),
      ];

  void change(int id, Episode Function(Episode) update) =>
      state = AsyncData([
        for (final episode in state.requireValue)
          episode.episodeId == id ? update(episode) : episode,
      ]);
}

class _FakePodcasts extends AllPodcasts {
  @override
  Future<List<Podcast>> build() async => [];
}

class _FakePlayer extends PlayerRepository {
  @override
  EpisodePlayerState build() => EpisodePlayerState(
        playing: false,
        processingState: AudioProcessingState.idle,
        progress: Duration.zero,
        buffered: Duration.zero,
        total: Duration.zero,
      );

  @override
  Future<void> setAudioSource(Episode currentEpisode) async {
    state = state.copyWith(
      currentEpisode: currentEpisode,
      playing: true,
      processingState: AudioProcessingState.ready,
      progress: Duration(milliseconds: currentEpisode.progress),
      total: Duration(milliseconds: currentEpisode.total),
    );
    (ref.read(allEpisodesProvider.notifier) as _FakeEpisodes).change(
      currentEpisode.episodeId,
      (e) => e.copyWith(updatedAt: DateTime(2026, 7)),
    );
  }

  @override
  Future<void> pause() async => state = state.copyWith(playing: false);

  void moveTo(Duration position) => state = state.copyWith(progress: position);
}
