import 'dart:math';

import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rockserwis_podcaster/components/cover.dart';
import 'package:rockserwis_podcaster/components/episodes_list.dart';
import 'package:rockserwis_podcaster/components/player_central_button.dart';
import 'package:rockserwis_podcaster/models/episode.dart';
import 'package:rockserwis_podcaster/providers/episode_repository.dart';
import 'package:rockserwis_podcaster/providers/player_repository.dart';
import 'package:rockserwis_podcaster/providers/podcast_repository.dart';
import 'package:rockserwis_podcaster/utils/episode_format.dart';

/// Unfinished episodes, each resumed with one tap. Empty when there are none.
///
/// The cards stay in place while the list is on screen, also when one of them
/// is played or finished: a card that moved or vanished when tapped would look
/// dismissed, and put another episode under the user's finger. The list is
/// sorted again, latest first, when it is refreshed or was out of sight.
class ContinueListening extends ConsumerStatefulWidget {
  const ContinueListening({super.key});

  @override
  ConsumerState<ContinueListening> createState() => _ContinueListeningState();
}

class _ContinueListeningState extends ConsumerState<ContinueListening> {
  /// The IDs of the episodes shown, in order.
  List<int> _order = [];

  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onHide: _sortAgain);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _sortAgain() => setState(() => _order = []);

  /// The episodes to show: those already shown keep their place, and new ones
  /// are added at the end.
  List<Episode> _episodes() {
    final unfinished = ref.watch(unfinishedEpisodesProvider).value ?? const [];
    final all = ref.watch(allEpisodesProvider).value ?? const [];
    final shown = _order.toSet();
    final byId = {
      for (final episode in all)
        if (shown.contains(episode.episodeId)) episode.episodeId: episode,
    };

    final episodes = [
      for (final id in _order)
        // Clearing the history empties this list, too.
        if (byId[id] case final episode? when episode.isInHistory) episode,
      for (final episode in unfinished)
        if (!shown.contains(episode.episodeId)) episode,
    ];
    _order = [for (final episode in episodes) episode.episodeId];
    return episodes;
  }

  @override
  Widget build(BuildContext context) {
    // Tickers are off while another tab or page covers this one.
    if (!TickerMode.valuesOf(context).enabled) _order = [];
    // Pull to refresh reloads the podcasts.
    ref.listen(allPodcastsProvider, (previous, next) {
      if ((previous?.isLoading ?? false) && !next.isLoading) _sortAgain();
    });

    final episodes = _episodes();
    if (episodes.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Text(
            'Continue listening',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            // Leaves the edge of the next card visible.
            final width = episodes.length == 1
                ? constraints.maxWidth - 32
                : min(constraints.maxWidth * 0.84, 380.0);

            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    for (final episode in episodes)
                      SizedBox(
                        key: ValueKey(episode.episodeId),
                        width: width,
                        child: _ResumeCard(
                          episode: episode,
                          onTap: () => playEpisode(
                            context,
                            ref,
                            episode,
                            queue: episodes,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _ResumeCard extends ConsumerWidget {
  const _ResumeCard({required this.episode, required this.onTap});

  final Episode episode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = episodeCoverPath(ref, episode);
    final isCurrent = ref.watch(currentEpisodeIdProvider) == episode.episodeId;
    final episodeNow = isCurrent ? _withPlayerProgress(ref) : episode;

    return CoverTheme(
      path: path,
      child: Builder(
        builder: (context) {
          final theme = Theme.of(context);
          final scheme = theme.colorScheme;
          final onCard = scheme.onPrimaryContainer;

          return Semantics(
            button: true,
            label: isCurrent ? 'Open the player' : 'Resume',
            child: Material(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Cover(path: path, size: 92),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              episode.name,
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: onCard,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${episodeNow.shortDate} · ${episodeNow.statusLabel}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: onCard,
                              ),
                            ),
                            const SizedBox(height: 10),
                            LinearProgressIndicator(
                              value: episodeNow.progressFraction,
                              borderRadius: BorderRadius.circular(2),
                              color: onCard,
                              backgroundColor: onCard.withValues(alpha: 0.24),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (isCurrent)
                        const CentralButton(size: 48)
                      else
                        SizedBox.square(
                          dimension: 48,
                          child: Icon(
                            Icons.play_arrow_rounded,
                            size: 40,
                            color: onCard,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// [episode] with the player's position, which is saved only now and then.
  Episode _withPlayerProgress(WidgetRef ref) {
    final (progress, total) = ref.watch(
      playerRepositoryProvider.select(
        // While loading, the player still has the previous episode's position.
        (player) => player.processingState == AudioProcessingState.loading
            ? (0, 0)
            : (player.progress.inSeconds, player.total.inSeconds),
      ),
    );
    if (progress <= 0 || total <= 0) return episode;
    return episode.copyWith(progress: progress * 1000, total: total * 1000);
  }
}
