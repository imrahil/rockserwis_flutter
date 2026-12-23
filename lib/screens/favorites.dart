import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rockserwis_podcaster/screens/favorite_episodes_page.dart';
import 'package:rockserwis_podcaster/screens/favorite_podcasts_page.dart';

class FavoritesPage extends ConsumerWidget {
  const FavoritesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            'Favorites',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Podcasts'),
              Tab(text: 'Episodes'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [FavoritePodcastsPage(), FavoriteEpisodesPage()],
        ),
      ),
    );
  }
}
