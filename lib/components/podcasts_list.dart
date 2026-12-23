import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:rockserwis_podcaster/app_routes.dart';
import 'package:rockserwis_podcaster/components/cover.dart';
import 'package:rockserwis_podcaster/components/empty_state.dart';
import 'package:rockserwis_podcaster/models/podcast.dart';

/// A scrolling grid of podcast covers.
class PodcastsList extends StatelessWidget {
  final List<Podcast> podcasts;
  final Future<void> Function()? onRefresh;
  final EmptyState? emptyState;

  const PodcastsList({
    super.key,
    required this.podcasts,
    this.onRefresh,
    this.emptyState,
  });

  @override
  Widget build(BuildContext context) {
    final list = CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        if (podcasts.isEmpty && emptyState != null)
          SliverFillRemaining(hasScrollBody: false, child: emptyState)
        else
          SliverPodcastsGrid(podcasts: podcasts),
      ],
    );

    if (onRefresh == null) return list;
    return RefreshIndicator(onRefresh: onRefresh!, child: list);
  }
}

class SliverPodcastsGrid extends StatelessWidget {
  const SliverPodcastsGrid({super.key, required this.podcasts});

  final List<Podcast> podcasts;

  static const _gap = 16.0;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scaler = MediaQuery.textScalerOf(context);

    // The text below a cover: two lines for the name and one for the authors.
    double lines(TextStyle style, int count) =>
        scaler.scale(style.fontSize!) * style.height! * count;
    final textHeight =
        8 +
        lines(textTheme.titleSmall!, 2) +
        2 +
        lines(textTheme.bodySmall!, 1) +
        2;

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(_gap, 8, _gap, 24),
      sliver: SliverLayoutBuilder(
        builder: (context, constraints) {
          final columns = (constraints.crossAxisExtent / 190).round().clamp(
            2,
            6,
          );
          final width =
              (constraints.crossAxisExtent - _gap * (columns - 1)) / columns;

          return SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: _gap,
              mainAxisSpacing: 12,
              mainAxisExtent: width + textHeight,
            ),
            itemCount: podcasts.length,
            itemBuilder: (context, index) =>
                PodcastTile(podcast: podcasts[index]),
          );
        },
      ),
    );
  }
}

class PodcastTile extends StatelessWidget {
  const PodcastTile({super.key, required this.podcast});

  final Podcast podcast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push(
          '${AppRoutes.podcasts}/${AppRoutes.episodes}',
          extra: podcast,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Cover(path: podcast.image),
            const SizedBox(height: 8),
            Text(
              podcast.podcastName,
              style: theme.textTheme.titleSmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (podcast.authors.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                podcast.authors.map((author) => author.name).join(', '),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
