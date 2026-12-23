import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rockserwis_podcaster/components/cover.dart';
import 'package:rockserwis_podcaster/components/empty_state.dart';
import 'package:rockserwis_podcaster/components/episodes_list.dart';
import 'package:rockserwis_podcaster/components/player_central_button.dart';
import 'package:rockserwis_podcaster/components/progress_bar.dart';
import 'package:rockserwis_podcaster/models/episode.dart';
import 'package:rockserwis_podcaster/providers/episode_repository.dart';
import 'package:rockserwis_podcaster/providers/player_repository.dart';
import 'package:rockserwis_podcaster/providers/podcast_repository.dart';
import 'package:rockserwis_podcaster/utils/episode_format.dart';

/// The full-screen player, in the colours of the episode's cover.
class Player extends ConsumerWidget {
  const Player({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final episode = ref.watch(
      playerRepositoryProvider.select((player) => player.currentEpisode),
    );

    if (episode == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
          icon: Icons.play_circle_outline,
          title: 'Nothing playing',
          message: 'Pick an episode and it will play here.',
        ),
      );
    }

    final path = episodeCoverPath(ref, episode);

    return CoverTheme(
      path: path,
      child: Builder(
        builder: (context) {
          final scheme = Theme.of(context).colorScheme;

          return GestureDetector(
            onVerticalDragEnd: (details) {
              if ((details.primaryVelocity ?? 0) > 700) {
                Navigator.of(context).maybePop();
              }
            },
            child: Scaffold(
              backgroundColor: scheme.primaryContainer,
              appBar: AppBar(
                backgroundColor: scheme.primaryContainer,
                foregroundColor: scheme.onPrimaryContainer,
                leading: IconButton(
                  icon: const Icon(Icons.keyboard_arrow_down, size: 32),
                  tooltip: 'Close the player',
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                actions: [
                  IconButtonTheme(
                    data: IconButtonThemeData(
                      style: IconButton.styleFrom(
                        foregroundColor: scheme.onPrimaryContainer,
                      ),
                    ),
                    child: Row(
                      children: [
                        DownloadButton(episode: _stored(ref, episode)),
                        _FavoriteButton(episodeId: episode.episodeId),
                        const SizedBox(width: 4),
                      ],
                    ),
                  ),
                ],
              ),
              body: SafeArea(
                top: false,
                child: LayoutBuilder(
                  builder: (context, constraints) =>
                      constraints.maxWidth > constraints.maxHeight
                      ? _wide(path, episode, constraints)
                      : _tall(path, episode, constraints),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// The player's copy of an episode misses later changes to its download.
  Episode _stored(WidgetRef ref, Episode episode) =>
      ref.watch(
        allEpisodesProvider.select(
          (episodes) => episodes.value
              ?.where((stored) => stored.episodeId == episode.episodeId)
              .firstOrNull,
        ),
      ) ??
      episode;

  Widget _tall(String path, Episode episode, BoxConstraints constraints) {
    // Scrolls only when large text leaves too little room for the controls.
    return SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Cover(
                path: path,
                size: min(
                  constraints.maxWidth - 48,
                  constraints.maxHeight * 0.52,
                ),
                radius: 20,
              ),
              Column(
                children: [
                  const SizedBox(height: 24),
                  _EpisodeTitle(episode: episode),
                  const SizedBox(height: 20),
                  const AudioProgressBar(),
                  const SizedBox(height: 16),
                  const _Controls(),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _wide(String path, Episode episode, BoxConstraints constraints) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
      child: Row(
        children: [
          Cover(
            path: path,
            size: min(constraints.maxHeight - 16, constraints.maxWidth * 0.4),
            radius: 20,
          ),
          const SizedBox(width: 32),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    _EpisodeTitle(episode: episode),
                    const SizedBox(height: 16),
                    const AudioProgressBar(),
                    const SizedBox(height: 8),
                    const _Controls(),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EpisodeTitle extends ConsumerWidget {
  const _EpisodeTitle({required this.episode});

  final Episode episode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final color = Theme.of(context).colorScheme.onPrimaryContainer;
    final podcastName = ref.watch(
      podcastsByIdProvider.select(
        (podcasts) => podcasts[episode.podcastId]?.podcastName,
      ),
    );

    return SizedBox(
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            episode.name,
            style: textTheme.headlineMedium?.copyWith(color: color),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          Text(
            [
              if (podcastName != null && podcastName != episode.name)
                podcastName,
              episode.shortDate,
            ].join(' · '),
            style: textTheme.bodyLarge?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

class _FavoriteButton extends ConsumerWidget {
  const _FavoriteButton({required this.episodeId});

  final int episodeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFavorited =
        ref.watch(watchFavoritedEpisodeProvider(episodeId)).value ?? false;

    return IconButton(
      icon: Icon(isFavorited ? Icons.favorite : Icons.favorite_outline),
      tooltip: isFavorited ? 'Remove from favorites' : 'Add to favorites',
      onPressed: () => ref
          .read(allEpisodesProvider.notifier)
          .toggleFavoriteEpisode(episodeId),
    );
  }
}

class _Controls extends ConsumerWidget {
  const _Controls();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.read(playerRepositoryProvider.notifier);
    final color = Theme.of(context).colorScheme.onPrimaryContainer;

    Widget button(IconData icon, String tooltip, VoidCallback onPressed) =>
        IconButton(
          icon: Icon(icon),
          iconSize: 34,
          color: color,
          tooltip: tooltip,
          onPressed: onPressed,
        );

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        button(
          Icons.skip_previous_rounded,
          'Previous episode',
          player.skipToPrevious,
        ),
        button(Icons.replay_30_rounded, 'Rewind 30 seconds', player.rewind),
        const CentralButton(),
        button(
          Icons.forward_30_rounded,
          'Forward 30 seconds',
          player.fastForward,
        ),
        button(Icons.skip_next_rounded, 'Next episode', player.skipToNext),
      ],
    );
  }
}
