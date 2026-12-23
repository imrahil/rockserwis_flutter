import 'package:flutter_test/flutter_test.dart';
import 'package:rockserwis_podcaster/utils/search.dart';

import '../api/api_test.data.dart';

void main() {
  List<String> search(String query) => [
    for (final podcast in searchPodcasts(parsedMockPodcasts, query))
      podcast.podcastName,
  ];

  test('returns every podcast for an empty query', () {
    expect(search('  '), hasLength(parsedMockPodcasts.length));
  });

  test('ignores case and Polish diacritics', () {
    expect(search('zelaza'), ['Epoka Żelaza']);
    expect(search('ŻELAZA'), ['Epoka Żelaza']);
  });

  test('finds podcasts by host', () {
    expect(search('jagiello'), ['Będzie głłośno']);
  });

  test('returns nothing when there is no match', () {
    expect(search('xyz'), isEmpty);
  });
}
