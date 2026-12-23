import 'package:flutter_test/flutter_test.dart';
import 'package:rockserwis_podcaster/utils/episode_format.dart';

import '../api/api_test.data.dart';

void main() {
  final episode = parsedMockEpisodes.first;

  test('formats lengths', () {
    expect(formatLength(const Duration(minutes: 58)), '58 min');
    expect(formatLength(const Duration(minutes: 60)), '1 h');
    expect(formatLength(const Duration(seconds: 23805)), '6 h 37 min');
  });

  test('describes an episode that was not started', () {
    expect(episode.statusLabel, '1 h');
    expect(episode.copyWith(episodeDuration: 0).statusLabel, isNull);
  });

  test('describes progress', () {
    final started = episode.copyWith(progress: 600000, total: 3600000);
    expect(started.statusLabel, '50 min left');
    expect(started.isFinished, isFalse);

    final finished = episode.copyWith(progress: 3590000, total: 3600000);
    expect(finished.statusLabel, 'Played');
    expect(finished.isFinished, isTrue);
  });
}
