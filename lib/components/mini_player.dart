import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rockserwis_podcaster/app_routes.dart';
import 'package:rockserwis_podcaster/components/cover.dart';
import 'package:rockserwis_podcaster/components/player_central_button.dart';
import 'package:rockserwis_podcaster/providers/player_repository.dart';
import 'package:rockserwis_podcaster/utils/episode_format.dart';

/// The current episode, above the navigation bar. Tap it to open the player.
/// Takes no space when nothing has been played yet.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final episode = ref.watch(
      playerRepositoryProvider.select((player) => player.currentEpisode),
    );
    if (episode == null) return const SizedBox.shrink();

    final path = episodeCoverPath(ref, episode);

    return CoverTheme(
      path: path,
      child: Builder(
        builder: (context) {
          final theme = Theme.of(context);
          final scheme = theme.colorScheme;
          final onBar = scheme.onPrimaryContainer;

          return Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
            child: Material(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => context.push(AppRoutes.player),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Row(
                        children: [
                          Cover(path: path, size: 48, radius: 10),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Semantics(
                              button: true,
                              hint: 'Open the player',
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    episode.name,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      color: onBar,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    episode.shortDate,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: onBar,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const CentralButton(size: 48),
                        ],
                      ),
                    ),
                    const _MiniProgress(),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MiniProgress extends ConsumerWidget {
  const _MiniProgress();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fraction = ref.watch(
      playerRepositoryProvider.select((player) {
        final total = player.total.inMilliseconds;
        return total > 0
            ? (player.progress.inMilliseconds / total).clamp(0.0, 1.0)
            : 0.0;
      }),
    );
    final color = Theme.of(context).colorScheme.onPrimaryContainer;

    return ExcludeSemantics(
      child: LinearProgressIndicator(
        value: fraction,
        minHeight: 3,
        color: color,
        backgroundColor: color.withValues(alpha: 0.2),
      ),
    );
  }
}
