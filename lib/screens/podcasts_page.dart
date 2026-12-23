import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rockserwis_podcaster/app_routes.dart';
import 'package:rockserwis_podcaster/components/continue_listening.dart';
import 'package:rockserwis_podcaster/components/empty_state.dart';
import 'package:rockserwis_podcaster/components/error_prompt.dart';
import 'package:rockserwis_podcaster/components/podcasts_list.dart';
import 'package:rockserwis_podcaster/providers/podcast_repository.dart';
import 'package:rockserwis_podcaster/utils/logger.dart';
import 'package:rockserwis_podcaster/utils/search.dart';

class PodcastsPage extends ConsumerStatefulWidget {
  const PodcastsPage({super.key});

  @override
  ConsumerState<PodcastsPage> createState() => _PodcastsPageState();
}

class _PodcastsPageState extends ConsumerState<PodcastsPage> {
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final podcastsAsync = ref.watch(allPodcastsProvider);
    final searching = _search.text.trim().isNotEmpty;

    return Scaffold(
      body: RefreshIndicator(
        // Below the app bar and the search field.
        edgeOffset: MediaQuery.paddingOf(context).top + kToolbarHeight + 72,
        onRefresh: () => ref.refresh(allPodcastsProvider.future),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverAppBar(
              pinned: true,
              title: Text(
                'Rockserwis.fm',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.settings_outlined),
                  tooltip: 'Settings',
                  onPressed: () => context.push(AppRoutes.settings),
                ),
                const SizedBox(width: 4),
              ],
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(72),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: SearchBar(
                    controller: _search,
                    hintText: 'Search shows and hosts',
                    leading: const Padding(
                      padding: EdgeInsets.only(left: 8),
                      child: Icon(Icons.search),
                    ),
                    trailing: [
                      if (_search.text.isNotEmpty)
                        IconButton(
                          icon: const Icon(Icons.close),
                          tooltip: 'Clear search',
                          onPressed: _search.clear,
                        ),
                    ],
                    textInputAction: TextInputAction.search,
                    onTapOutside: (_) =>
                        FocusManager.instance.primaryFocus?.unfocus(),
                  ),
                ),
              ),
            ),
            ...podcastsAsync.when(
              skipLoadingOnReload: true,
              data: (podcasts) {
                final found = searchPodcasts(podcasts, _search.text);

                return [
                  if (!searching) ...[
                    const SliverToBoxAdapter(child: ContinueListening()),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
                        child: Text(
                          'All shows',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                    ),
                  ],
                  if (searching && found.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyState(
                        icon: Icons.search_off,
                        title: 'No shows found',
                        message:
                            'Nothing matches "${_search.text.trim()}". Try '
                            'part of a show or host name.',
                      ),
                    )
                  else
                    SliverPodcastsGrid(podcasts: found),
                ];
              },
              loading: () => const [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
              error: (e, st) {
                logger.e('Error loading podcasts', error: e, stackTrace: st);
                return [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: ErrorPrompt(
                        message:
                            'Could not load podcasts.\nCheck your connection.',
                        onRetry: () => ref.invalidate(allPodcastsProvider),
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
