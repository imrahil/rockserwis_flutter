import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rockserwis_podcaster/providers/volume_boost.dart';
import 'package:rockserwis_podcaster/screens/settings_page.dart';
import 'package:rockserwis_podcaster/utils/const.dart';
import 'package:rockserwis_podcaster/utils/shared_preferences_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _buildContainer(Map<String, Object> initial) async {
  SharedPreferences.setMockInitialValues(initial);
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWith((ref) async => prefs),
    ],
  );
  addTearDown(container.dispose);
  await container.read(sharedPreferencesProvider.future);
  return container;
}

void main() {
  test('is off when nothing, or an unknown value, is saved', () async {
    expect((await _buildContainer({})).read(volumeBoostProvider),
        VolumeBoost.off);
    expect(
        (await _buildContainer({Const.volumeBoostKey: 'huge'}))
            .read(volumeBoostProvider),
        VolumeBoost.off);
  });

  test('reads the saved boost', () async {
    final container = await _buildContainer({Const.volumeBoostKey: 'high'});
    expect(container.read(volumeBoostProvider), VolumeBoost.high);
  });

  testWidgets('is chosen on the settings page and saved', (tester) async {
    // A narrow phone, where four options still have to fit.
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = await _buildContainer({});

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: SettingsPage()),
    ));
    await tester.tap(find.text('Medium'));
    await tester.pumpAndSettle();

    expect(container.read(volumeBoostProvider), VolumeBoost.medium);
    final prefs = container.read(sharedPreferencesProvider).requireValue;
    expect(prefs.getString(Const.volumeBoostKey), 'medium');
    expect(tester.takeException(), isNull);
  });
}
