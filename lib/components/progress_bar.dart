import 'package:audio_video_progress_bar/audio_video_progress_bar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rockserwis_podcaster/providers/player_repository.dart';

/// The player's seek bar, for use on a primaryContainer background.
class AudioProgressBar extends ConsumerWidget {
  const AudioProgressBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playerRepository = ref.watch(playerRepositoryProvider);
    final color = Theme.of(context).colorScheme.onPrimaryContainer;

    return ProgressBar(
      progress: playerRepository.progress,
      buffered: playerRepository.buffered,
      total: playerRepository.total,
      onSeek: ref.read(playerRepositoryProvider.notifier).seek,
      barHeight: 6,
      thumbRadius: 8,
      thumbGlowRadius: 22,
      minInteractiveHeight: 48,
      progressBarColor: color,
      thumbColor: color,
      bufferedBarColor: color.withValues(alpha: 0.24),
      baseBarColor: color.withValues(alpha: 0.2),
      timeLabelTextStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}
