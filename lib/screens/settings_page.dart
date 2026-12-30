import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rockserwis_podcaster/api/api.dart';
import 'package:rockserwis_podcaster/app_routes.dart';
import 'package:rockserwis_podcaster/providers/download_settings.dart';
import 'package:rockserwis_podcaster/providers/volume_boost.dart';
import 'package:rockserwis_podcaster/utils/analytics.dart';
import 'package:rockserwis_podcaster/utils/app_theme_mode.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  static const _storageOptions = <int, String>{
    250: '250 MB',
    500: '500 MB',
    1024: '1 GB',
    2048: '2 GB',
    5120: '5 GB',
    0: 'Unlimited',
  };

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    await ref.read(apiRepositoryProvider).logout();
    ref.read(analyticsProvider).logLogout();

    if (!context.mounted) return;
    while (context.canPop()) {
      context.pop();
    }
    context.go(AppRoutes.login);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(appThemeModeProvider);
    final volumeBoost = ref.watch(volumeBoostProvider);
    final settings = ref.watch(downloadSettingsProvider);
    final settingsNotifier = ref.read(downloadSettingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          _SectionHeader(title: 'Appearance'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(value: ThemeMode.system, label: Text('System')),
                ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
              ],
              selected: {themeMode},
              showSelectedIcon: false,
              onSelectionChanged: (selection) => ref
                  .read(appThemeModeProvider.notifier)
                  .setTheme(selection.single),
            ),
          ),
          const _SectionHeader(title: 'Playback'),
          const ListTile(
            leading: Icon(Icons.volume_up),
            title: Text('Volume boost'),
            subtitle: Text('Makes quiet episodes louder'),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: SegmentedButton<VolumeBoost>(
              segments: [
                for (final boost in VolumeBoost.values)
                  ButtonSegment(value: boost, label: Text(boost.label)),
              ],
              selected: {volumeBoost},
              showSelectedIcon: false,
              onSelectionChanged: (selection) => ref
                  .read(volumeBoostProvider.notifier)
                  .setBoost(selection.single),
            ),
          ),
          _SectionHeader(title: 'Downloads'),
          SwitchListTile(
            secondary: const Icon(Icons.download),
            title: const Text('Enable downloads'),
            value: settings.downloadsEnabled,
            onChanged: settingsNotifier.setDownloadsEnabled,
          ),
          SwitchListTile(
            secondary: const Icon(Icons.wifi),
            title: const Text('Wi-Fi only'),
            subtitle: const Text('Block downloads on cellular network'),
            value: settings.wifiOnly,
            onChanged: settings.downloadsEnabled
                ? settingsNotifier.setWifiOnly
                : null,
          ),
          SwitchListTile(
            secondary: const Icon(Icons.auto_awesome),
            title: const Text('Auto-download new episodes'),
            subtitle: const Text('From favorited podcasts'),
            value: settings.autoDownloadFavorites,
            onChanged: settings.downloadsEnabled
                ? settingsNotifier.setAutoDownloadFavorites
                : null,
          ),
          ListTile(
            leading: const Icon(Icons.sd_storage),
            title: const Text('Max storage'),
            enabled: settings.downloadsEnabled,
            trailing: DropdownButton<int>(
              value: _storageOptions.containsKey(settings.maxStorageMb)
                  ? settings.maxStorageMb
                  : 1024,
              onChanged: settings.downloadsEnabled
                  ? (value) {
                      if (value != null) {
                        settingsNotifier.setMaxStorageMb(value);
                      }
                    }
                  : null,
              items: _storageOptions.entries
                  .map(
                    (e) => DropdownMenuItem(value: e.key, child: Text(e.value)),
                  )
                  .toList(),
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.delete_sweep),
            title: const Text('Auto-delete after played'),
            value: settings.autoDeleteAfterPlayed,
            onChanged: settings.downloadsEnabled
                ? settingsNotifier.setAutoDeleteAfterPlayed
                : null,
          ),
          const _SectionHeader(title: 'Account'),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Log out'),
            onTap: () => _logout(context, ref),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Text(title, style: Theme.of(context).textTheme.titleLarge),
    );
  }
}
