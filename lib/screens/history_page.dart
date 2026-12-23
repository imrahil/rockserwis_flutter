import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rockserwis_podcaster/components/empty_state.dart';
import 'package:rockserwis_podcaster/components/episodes_list.dart';
import 'package:rockserwis_podcaster/components/error_prompt.dart';
import 'package:rockserwis_podcaster/providers/episode_repository.dart';
import 'package:rockserwis_podcaster/utils/logger.dart';

class HistoryPage extends ConsumerWidget {
  const HistoryPage({super.key});

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear history?'),
        content: const Text(
          'This also empties "Continue listening". Favorites and downloads '
          'stay.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Clear history'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(allEpisodesProvider.notifier).resetTimestamp();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyEpisodesAsync = ref.watch(historyEpisodesProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'History',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Clear history',
            onPressed: historyEpisodesAsync.value?.isNotEmpty ?? false
                ? () => _confirmClear(context, ref)
                : null,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: historyEpisodesAsync.when(
        skipLoadingOnReload: true,
        data: (episodes) => EpisodesList(
          episodes: episodes,
          emptyState: const EmptyState(
            icon: Icons.history,
            title: 'No history yet',
            message: 'Episodes you played in the last 10 days appear here.',
          ),
          onRefresh: () => ref.refresh(historyEpisodesProvider.future),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) {
          logger.e('Error loading history', error: e, stackTrace: st);
          return Center(
            child: ErrorPrompt(
              message: 'Could not load history.',
              onRetry: () => ref.invalidate(historyEpisodesProvider),
            ),
          );
        },
      ),
    );
  }
}
