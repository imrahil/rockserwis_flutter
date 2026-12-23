import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mockito/annotations.dart';
import 'package:rockserwis_podcaster/api/api.dart';
import 'package:rockserwis_podcaster/components/cover.dart';
import 'package:rockserwis_podcaster/components/podcasts_list.dart';
import 'package:rockserwis_podcaster/utils/shared_preferences_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_test.data.dart';
import 'podcasts_list_test.mocks.dart';

@GenerateMocks([http.Client])
void main() {
  group('PodcastsList', () {
    late ApiRepository api;
    late MockClient mockClient;

    setUp(() {
      mockClient = MockClient();
      SharedPreferences.setMockInitialValues({});
    });

    testWidgets('displays podcasts correctly', (WidgetTester tester) async {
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
          ],
          child: MaterialApp(
            home: Scaffold(
              body: PodcastsList(
                podcasts: parsedMockPodcasts,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(PodcastTile), findsNWidgets(parsedMockPodcasts.length));
      expect(find.byType(Cover), findsNWidgets(parsedMockPodcasts.length));

      for (var i = 0; i < parsedMockPodcasts.length; i++) {
        final podcast = parsedMockPodcasts[i];
        expect(find.text(podcast.podcastName), findsOneWidget);
        expect(
          find.text(podcast.authors.map((author) => author.name).join(', ')),
          findsOneWidget,
        );
      }
    });
  });
}
