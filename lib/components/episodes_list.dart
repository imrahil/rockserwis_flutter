import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rockserwis_podcaster/app_routes.dart';
import 'package:rockserwis_podcaster/components/cover.dart';
import 'package:rockserwis_podcaster/components/empty_state.dart';
import 'package:rockserwis_podcaster/models/episode.dart';
import 'package:rockserwis_podcaster/models/podcast.dart';
import 'package:rockserwis_podcaster/providers/download_repository.dart';
import 'package:rockserwis_podcaster/providers/download_settings.dart';
import 'package:rockserwis_podcaster/providers/player_repository.dart';
import 'package:rockserwis_podcaster/utils/episode_format.dart';

/// Plays [episode], or opens the player when it is already the current one.
void playEpisode(
  BuildContext context,
  WidgetRef ref,
  Episode episode, {
  required List<Episode> queue,
}) {
  if (!episode.hasPodcast) return;

  if (ref.read(currentEpisodeIdProvider) == episode.episodeId) {
    context.push(AppRoutes.player);
    return;
  }

  ref.read(playerRepositoryProvider.notifier)
    ..setEpisodes(queue)
    ..setAudioSource(episode);
}

/// A scrolling list of episodes from different podcasts, or from
/// [currentPodcast].
class EpisodesList extends StatelessWidget {
  final List<Episode> episodes;
  final Podcast? currentPodcast;
  final Future<void> Function()? onRefresh;
  final EmptyState? emptyState;

  const EpisodesList({
    super.key,
    required this.episodes,
    this.currentPodcast,
    this.onRefresh,
    this.emptyState,
  });

  @override
  Widget build(BuildContext context) {
    final list = CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        if (episodes.isEmpty && emptyState != null)
          SliverFillRemaining(hasScrollBody: false, child: emptyState)
        else
          SliverEpisodesList(
            episodes: episodes,
            currentPodcast: currentPodcast,
          ),
      ],
    );

    if (onRefresh == null) return list;
    return RefreshIndicator(onRefresh: onRefresh!, child: list);
  }
}

class SliverEpisodesList extends StatelessWidget {
  const SliverEpisodesList({
    super.key,
    required this.episodes,
    this.currentPodcast,
  });

  final List<Episode> episodes;
  final Podcast? currentPodcast;

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.only(top: 4, bottom: 24),
      sliver: SliverList.builder(
        itemCount: episodes.length,
        itemBuilder: (context, index) => EpisodeListTile(
          currentEpisode: episodes[index],
          episodes: episodes,
          currentPodcast: currentPodcast,
        ),
      ),
    );
  }
}

class EpisodeListTile extends ConsumerWidget {
  const EpisodeListTile({
    super.key,
    required this.episodes,
    required this.currentEpisode,
    this.currentPodcast,
  });

  final List<Episode> episodes;
  final Episode currentEpisode;
  final Podcast? currentPodcast;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isCurrent =
        ref.watch(currentEpisodeIdProvider) == currentEpisode.episodeId;

    // Many shows give every episode the show's name. On the show's own page
    // the date is then what tells the episodes apart.
    final datedOnly = currentEpisode.name == currentPodcast?.podcastName;
    final title = datedOnly ? currentEpisode.longDate : currentEpisode.name;
    return Material(
      color: isCurrent ? scheme.surfaceContainerHigh : Colors.transparent,
      child: InkWell(
        onTap: () => playEpisode(context, ref, currentEpisode, queue: episodes),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
          child: Row(
            children: [
              Cover(
                path: episodeCoverPath(ref, currentEpisode),
                size: 64,
                radius: 10,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (isCurrent) ...[
                          Icon(
                            Icons.graphic_eq,
                            size: 16,
                            color: scheme.primary,
                            semanticLabel: 'In the player',
                          ),
                          const SizedBox(width: 6),
                        ],
                        if (currentEpisode.isFavorited) ...[
                          Icon(
                            Icons.favorite,
                            size: 14,
                            color: scheme.onSurfaceVariant,
                            semanticLabel: 'Favorite',
                          ),
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          child: _EpisodeDetails(
                            episode: currentEpisode,
                            showDate: !datedOnly,
                          ),
                        ),
                      ],
                    ),
                    if (currentEpisode.isStarted &&
                        !currentEpisode.isFinished) ...[
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: currentEpisode.progressFraction,
                        minHeight: 3,
                        borderRadius: BorderRadius.circular(2),
                        backgroundColor: scheme.surfaceContainerHighest,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 4),
              DownloadButton(episode: currentEpisode),
            ],
          ),
        ),
      ),
    );
  }
}

/// The episode's date and status, or how far its download has come.
class _EpisodeDetails extends ConsumerWidget {
  const _EpisodeDetails({required this.episode, required this.showDate});

  final Episode episode;
  final bool showDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final progress = episode.downloadedPath == null &&
            ref.watch(downloadSettingsProvider).downloadsEnabled
        ? ref.watch(downloadProgressProvider(episode.episodeId)).value
        : null;
    final downloading = progress != null && progress > 0 && progress < 1;

    return Text(
      [
        if (showDate) episode.shortDate,
        if (downloading)
          'Downloading ${(progress * 100).floor()}%'
        else
          ?episode.statusLabel,
      ].join(' · '),
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
        // Keeps the text from shifting as the percentage counts up.
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

/// A download's progress as a ring around a stop symbol. Spins while
/// [progress] is 0: the download is queued or connecting.
class DownloadProgressRing extends StatelessWidget {
  const DownloadProgressRing({super.key, required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    Widget ring(double? value) => CircularProgressIndicator(
          value: value,
          strokeWidth: 3,
          strokeCap: StrokeCap.round,
          trackGap: 3,
          // The current Material 3 look, with a gap between ring and track.
          // ignore: deprecated_member_use
          year2023: false,
          color: scheme.primary,
          backgroundColor: scheme.surfaceContainerHighest,
        );

    return SizedBox.square(
      dimension: 30,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (progress > 0)
            // Progress arrives in steps: glide between them.
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progress),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 500),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) => ring(value),
            )
          else
            ring(null),
          Icon(Icons.stop_rounded, size: 16, color: scheme.onSurface),
        ],
      ),
    );
  }
}

/// Downloads the episode, and shows or cancels its download.
class DownloadButton extends ConsumerWidget {
  const DownloadButton({super.key, required this.episode});

  final Episode episode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(downloadSettingsProvider);
    if (!settings.downloadsEnabled) {
      return const SizedBox.shrink();
    }

    if (episode.downloadedPath != null) {
      return IconButton(
        icon: const Icon(Icons.download_done),
        tooltip: 'Downloaded: tap to remove',
        onPressed: () => _confirmDelete(context, ref),
      );
    }

    final progressAsync = ref.watch(
      downloadProgressProvider(episode.episodeId),
    );
    final progress = progressAsync.asData?.value;

    if (progress != null && progress >= 0 && progress < 1) {
      // Queued, but held back by the "Wi-Fi only" setting: say so rather
      // than show a spinner that never moves.
      if (settings.wifiOnly && ref.watch(onWifiProvider).value == false) {
        return IconButton(
          icon: const Icon(Icons.wifi_off),
          tooltip: 'Waiting for Wi-Fi',
          onPressed: () => _showWaitingForWifi(context, ref),
        );
      }

      return IconButton(
        icon: DownloadProgressRing(progress: progress),
        tooltip: 'Cancel download',
        onPressed: () => ref
            .read(downloadRepositoryProvider)
            .cancelDownload(episode.episodeId),
      );
    }

    return IconButton(
      icon: const Icon(Icons.download_outlined),
      tooltip: 'Download episode',
      onPressed: () =>
          ref.read(downloadRepositoryProvider).downloadEpisode(episode),
    );
  }

  Future<void> _showWaitingForWifi(BuildContext context, WidgetRef ref) async {
    final action = await showDialog<_WaitingForWifiAction>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Waiting for Wi-Fi'),
        content: const Text(
          'This download starts once you connect to Wi-Fi, because '
          '"Wi-Fi only" is on in Settings.',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.of(ctx).pop(_WaitingForWifiAction.cancel),
            child: const Text('Cancel download'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(ctx).pop(_WaitingForWifiAction.useMobileData),
            child: const Text('Use mobile data'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Wait'),
          ),
        ],
      ),
    );

    switch (action) {
      case _WaitingForWifiAction.cancel:
        await ref
            .read(downloadRepositoryProvider)
            .cancelDownload(episode.episodeId);
      case _WaitingForWifiAction.useMobileData:
        // Turns "Wi-Fi only" off, which also starts the queued downloads.
        await ref.read(downloadSettingsProvider.notifier).setWifiOnly(false);
      case null:
        break;
    }
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove download?'),
        content: Text('Delete the downloaded file for "${episode.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(downloadRepositoryProvider).deleteDownload(episode);
    }
  }
}

enum _WaitingForWifiAction { cancel, useMobileData }
