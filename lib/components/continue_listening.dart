import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rockserwis_podcaster/components/cover.dart';
import 'package:rockserwis_podcaster/components/episodes_list.dart';
import 'package:rockserwis_podcaster/models/episode.dart';
import 'package:rockserwis_podcaster/providers/episode_repository.dart';
import 'package:rockserwis_podcaster/providers/player_repository.dart';
import 'package:rockserwis_podcaster/utils/episode_format.dart';

/// Unfinished episodes, each resumed with one tap. Empty when there are none.
class ContinueListening extends ConsumerWidget {
  const ContinueListening({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unfinished = ref.watch(unfinishedEpisodesProvider).value ?? const [];
    // The mini player already shows the current episode.
    final currentId = ref.watch(currentEpisodeIdProvider);
    final episodes = unfinished
        .where((episode) => episode.episodeId != currentId)
        .toList();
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

    return CoverTheme(
      path: path,
      child: Builder(
        builder: (context) {
          final theme = Theme.of(context);
          final scheme = theme.colorScheme;
          final onCard = scheme.onPrimaryContainer;

          return Semantics(
            button: true,
            label: 'Resume',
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
                              '${episode.shortDate} · ${episode.statusLabel}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: onCard,
                              ),
                            ),
                            const SizedBox(height: 10),
                            LinearProgressIndicator(
                              value: episode.progressFraction,
                              borderRadius: BorderRadius.circular(2),
                              color: onCard,
                              backgroundColor: onCard.withValues(alpha: 0.24),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Icon(Icons.play_arrow_rounded, size: 40, color: onCard),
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
}
