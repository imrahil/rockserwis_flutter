import 'package:rockserwis_podcaster/models/podcast.dart';

const _polishLetters = {
  'ą': 'a',
  'ć': 'c',
  'ę': 'e',
  'ł': 'l',
  'ń': 'n',
  'ó': 'o',
  'ś': 's',
  'ź': 'z',
  'ż': 'z',
};

/// Lower case without Polish diacritics, so "zelaza" finds "Żelaza".
String foldForSearch(String text) => text.toLowerCase().replaceAllMapped(
  RegExp('[ąćęłńóśźż]'),
  (m) => _polishLetters[m[0]]!,
);

/// The podcasts whose name or author contains [query].
List<Podcast> searchPodcasts(List<Podcast> podcasts, String query) {
  final needle = foldForSearch(query.trim());
  if (needle.isEmpty) return podcasts;

  return podcasts
      .where(
        (podcast) =>
            foldForSearch(podcast.podcastName).contains(needle) ||
            podcast.authors.any(
              (author) => foldForSearch(author.name).contains(needle),
            ),
      )
      .toList();
}
