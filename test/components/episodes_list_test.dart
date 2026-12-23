import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mockito/annotations.dart';
import 'package:rockserwis_podcaster/api/api.dart';
import 'package:rockserwis_podcaster/components/cover.dart';
import 'package:rockserwis_podcaster/components/episodes_list.dart';
import 'package:rockserwis_podcaster/providers/download_repository.dart';
import 'package:rockserwis_podcaster/providers/player_repository.dart';
import 'package:rockserwis_podcaster/utils/episode_format.dart';
import 'package:rockserwis_podcaster/utils/shared_preferences_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_test.data.dart';
import 'episodes_list_test.mocks.dart';

@GenerateMocks([http.Client])
void main() {
  group('EpisodesList', () {
    late ApiRepository api;
    late MockClient mockClient;

    setUp(() {
      mockClient = MockClient();
      SharedPreferences.setMockInitialValues({});
    });

    testWidgets('displays episodes correctly', (WidgetTester tester) async {
      final sharedPreferences = await SharedPreferences.getInstance();
      api = ApiRepository(
        client: mockClient,
        sharedPreferences: sharedPreferences,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWith((ref) => sharedPreferences),
            apiRepositoryProvider.overrideWith((ref) => api),
            currentEpisodeIdProvider.overrideWith((ref) => null),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: EpisodesList(
                episodes: parsedMockEpisodes,
                currentPodcast: parsedMockPodcasts[0],
              ),
            ),
          ),
        ),
      );

      expect(find.byType(EpisodeListTile), findsNWidgets(parsedMockEpisodes.length));
      expect(find.byType(Cover), findsNWidgets(parsedMockEpisodes.length));

      for (var i = 0; i < parsedMockEpisodes.length; i++) {
        final episode = parsedMockEpisodes[i];
        expect(find.text(episode.name), findsWidgets);
        expect(
          find.text('${episode.shortDate} · ${episode.statusLabel}'),
          findsOneWidget,
        );
      }
    });

    Future<void> pumpQueuedDownloads(
      WidgetTester tester, {
      required bool onWifi,
    }) async {
      final sharedPreferences = await SharedPreferences.getInstance();
      api = ApiRepository(
        client: mockClient,
        sharedPreferences: sharedPreferences,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWith((ref) => sharedPreferences),
            apiRepositoryProvider.overrideWith((ref) => api),
            currentEpisodeIdProvider.overrideWith((ref) => null),
            // Every episode's download is queued but hasn't started.
            downloadProgressProvider
                .overrideWith((ref, episodeId) => Stream.value(0.0)),
            onWifiProvider.overrideWith((ref) => Stream.value(onWifi)),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: EpisodesList(
                episodes: parsedMockEpisodes,
                currentPodcast: parsedMockPodcasts[0],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    // Download buttons, not the cover images' loading placeholders.
    final downloadSpinners = find.byWidgetPredicate((widget) =>
        widget is CircularProgressIndicator && widget.strokeWidth == 2);

    testWidgets('shows downloads waiting for Wi-Fi', (tester) async {
      // "Wi-Fi only" is on by default.
      await pumpQueuedDownloads(tester, onWifi: false);

      expect(find.byIcon(Icons.wifi_off),
          findsNWidgets(parsedMockEpisodes.length));
      expect(downloadSpinners, findsNothing);

      await tester.tap(find.byIcon(Icons.wifi_off).first);
      // The cover images' placeholders keep animating: no pumpAndSettle().
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Waiting for Wi-Fi'), findsOneWidget);
      expect(find.text('Use mobile data'), findsOneWidget);
    });

    testWidgets('shows download progress on Wi-Fi', (tester) async {
      await pumpQueuedDownloads(tester, onWifi: true);

      expect(find.byIcon(Icons.wifi_off), findsNothing);
      expect(downloadSpinners, findsNWidgets(parsedMockEpisodes.length));
    });

    testWidgets('shows download progress when mobile data is allowed',
        (tester) async {
      SharedPreferences.setMockInitialValues({'downloads_wifi_only': false});
      await pumpQueuedDownloads(tester, onWifi: false);

      expect(find.byIcon(Icons.wifi_off), findsNothing);
      expect(downloadSpinners, findsNWidgets(parsedMockEpisodes.length));
    });
  });
}
