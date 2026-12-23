import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:rockserwis_podcaster/components/mini_player.dart';

class ScaffoldWithNestedNavigation extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const ScaffoldWithNestedNavigation({
    super.key,
    required this.navigationShell,
  });

  void _goBranch(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => ScaffoldWithNavigationBar(
        body: navigationShell,
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: _goBranch,
      ),
    );
  }
}

class ScaffoldWithNavigationBar extends StatelessWidget {
  final Widget body;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  const ScaffoldWithNavigationBar({
    super.key,
    required this.body,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: body,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiniPlayer(),
          NavigationBar(
            selectedIndex: selectedIndex,
            destinations: const [
              NavigationDestination(
                label: 'Podcasts',
                icon: Icon(Icons.podcasts),
              ),
              NavigationDestination(
                label: 'Favorites',
                icon: Icon(Icons.favorite_outline),
                selectedIcon: Icon(Icons.favorite),
              ),
              NavigationDestination(
                label: 'History',
                icon: Icon(Icons.history),
              ),
            ],
            onDestinationSelected: onDestinationSelected,
          ),
        ],
      ),
    );
  }
}
