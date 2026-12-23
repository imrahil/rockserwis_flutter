import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:rockserwis_podcaster/components/cover.dart';
import 'package:rockserwis_podcaster/components/empty_state.dart';
import 'package:rockserwis_podcaster/components/episodes_list.dart';
import 'package:rockserwis_podcaster/components/error_prompt.dart';
import 'package:rockserwis_podcaster/models/podcast.dart';
import 'package:rockserwis_podcaster/models/schedule.dart';
import 'package:rockserwis_podcaster/providers/episode_repository.dart';
import 'package:rockserwis_podcaster/providers/podcast_repository.dart';
import 'package:rockserwis_podcaster/providers/sort_order.dart';
import 'package:rockserwis_podcaster/utils/logger.dart';

class EpisodesPage extends ConsumerStatefulWidget {
  final Podcast currentPodcast;

  const EpisodesPage({super.key, required this.currentPodcast});

  @override
  ConsumerState<EpisodesPage> createState() => _EpisodesPageState();
}

class _EpisodesPageState extends ConsumerState<EpisodesPage> {
  final _scroll = ScrollController();
  final _headerKey = GlobalKey();
  final _titleVisible = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      // Name the show in the app bar once the header has scrolled away.
      final header = _headerKey.currentContext?.size?.height;
      _titleVisible.value = header == null || _scroll.offset > header * 0.6;
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _titleVisible.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The route's copy doesn't change when the favorite is toggled.
    final podcast =
        ref.watch(
          podcastsByIdProvider.select(
            (podcasts) => podcasts[widget.currentPodcast.podcastId],
          ),
        ) ??
        widget.currentPodcast;
    final episodesAsync = ref.watch(episodeListProvider(podcast.podcastId));
    final newestFirst =
        ref.watch(sortOrderProvider) == SortOrderType.descending;

    return Scaffold(
      body: RefreshIndicator(
        edgeOffset: MediaQuery.paddingOf(context).top + kToolbarHeight,
        onRefresh: () =>
            ref.refresh(episodeListProvider(podcast.podcastId).future),
        child: CustomScrollView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            CoverTheme(
              path: podcast.image,
              child: Builder(
                builder: (context) {
                  final scheme = Theme.of(context).colorScheme;

                  return SliverAppBar(
                    pinned: true,
                    backgroundColor: scheme.primaryContainer,
                    foregroundColor: scheme.onPrimaryContainer,
                    title: ValueListenableBuilder(
                      valueListenable: _titleVisible,
                      builder: (context, visible, child) => AnimatedOpacity(
                        opacity: visible ? 1 : 0,
                        duration: const Duration(milliseconds: 150),
                        child: child,
                      ),
                      child: Text(
                        podcast.podcastName,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                    actions: [
                      IconButton(
                        icon: Icon(
                          podcast.isFavorited
                              ? Icons.favorite
                              : Icons.favorite_outline,
                        ),
                        tooltip: podcast.isFavorited
                            ? 'Remove from favorites'
                            : 'Add to favorites',
                        onPressed: () => ref
                            .read(allPodcastsProvider.notifier)
                            .toggleFavoritePodcast(podcast),
                      ),
                      const SizedBox(width: 4),
                    ],
                  );
                },
              ),
            ),
            SliverToBoxAdapter(
              child: CoverTheme(
                path: podcast.image,
                child: _PodcastHeader(key: _headerKey, podcast: podcast),
              ),
            ),
            ...episodesAsync.when(
              skipLoadingOnReload: true,
              data: (episodes) => episodes.isEmpty
                  ? const [
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: EmptyState(
                          icon: Icons.podcasts,
                          title: 'No episodes yet',
                          message:
                              'This show has no recordings to play. Listen '
                              'live on rockserwis.fm.',
                        ),
                      ),
                    ]
                  : [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 8, 0),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  Intl.plural(
                                    episodes.length,
                                    one: '1 episode',
                                    other: '${episodes.length} episodes',
                                  ),
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ),
                              TextButton.icon(
                                icon: const Icon(Icons.swap_vert),
                                label: Text(
                                  newestFirst ? 'Newest first' : 'Oldest first',
                                ),
                                onPressed: () => ref
                                    .read(sortOrderProvider.notifier)
                                    .change(),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SliverEpisodesList(
                        episodes: episodes,
                        currentPodcast: podcast,
                      ),
                    ],
              loading: () => const [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
              error: (e, st) {
                logger.e('Error loading episodes', error: e, stackTrace: st);
                return [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: ErrorPrompt(
                        message:
                            'Could not load episodes.\nCheck your connection.',
                        onRetry: () => ref.invalidate(
                          episodeListProvider(podcast.podcastId),
                        ),
                      ),
                    ),
                  ),
                ];
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _PodcastHeader extends StatelessWidget {
  const _PodcastHeader({super.key, required this.podcast});

  final Podcast podcast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onPrimaryContainer;
    final hosts = podcast.authors.map((author) => author.name).join(', ');
    final schedule = scheduleLines(podcast.schedules);

    return Material(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Cover(path: podcast.image, size: 132, radius: 16),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    podcast.podcastName,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: color,
                    ),
                  ),
                  if (hosts.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      hosts,
                      style: theme.textTheme.bodyMedium?.copyWith(color: color),
                    ),
                  ],
                  if (schedule.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    for (final line in schedule)
                      Text(
                        line,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: color,
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// When the show is on air, with the days that share the same hours on one
/// line: "Mon, Tue 07:00–09:00".
List<String> scheduleLines(List<Schedule> schedules) {
  // The site counts weekdays from 0 = Monday, 3 January 2000 was a Monday.
  String day(int weekday) =>
      DateFormat('EEE').format(DateTime(2000, 1, 3 + weekday));
  String hour(String time) => time.length >= 5 ? time.substring(0, 5) : time;

  final sorted = [...schedules]..sort((a, b) => a.weekday - b.weekday);
  final days = <String, List<String>>{};
  for (final schedule in sorted) {
    final hours = '${hour(schedule.start)}–${hour(schedule.end)}';
    days.putIfAbsent(hours, () => []).add(day(schedule.weekday));
  }

  return [
    for (final MapEntry(key: hours, value: names) in days.entries)
      '${names.toSet().join(', ')} $hours',
  ];
}
