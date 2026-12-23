import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rockserwis_podcaster/providers/player_repository.dart';

/// Play, pause or replay, with a spinner while the episode is loading.
class CentralButton extends ConsumerWidget {
  const CentralButton({super.key, this.size = 80});

  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (processingState, playing) = ref.watch(
      playerRepositoryProvider.select(
        (player) => (player.processingState, player.playing),
      ),
    );
    final player = ref.read(playerRepositoryProvider.notifier);
    final scheme = Theme.of(context).colorScheme;

    if (processingState == AudioProcessingState.loading ||
        processingState == AudioProcessingState.buffering) {
      return SizedBox.square(
        dimension: size,
        child: Padding(
          padding: EdgeInsets.all(size * 0.2),
          child: CircularProgressIndicator(
            color: scheme.onPrimaryContainer,
            semanticsLabel: 'Loading',
          ),
        ),
      );
    }

    final (icon, tooltip, onPressed) = switch ((playing, processingState)) {
      (false, _) => (Icons.play_arrow_rounded, 'Play', player.play),
      (true, AudioProcessingState.completed) => (
        Icons.replay_rounded,
        'Replay',
        () => player.seek(Duration.zero),
      ),
      (true, _) => (Icons.pause_rounded, 'Pause', player.pause),
    };

    return IconButton(
      icon: Icon(icon),
      iconSize: size * 0.6,
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: Size.square(size),
        padding: EdgeInsets.zero,
        backgroundColor: scheme.onPrimaryContainer,
        foregroundColor: scheme.primaryContainer,
      ),
    );
  }
}
