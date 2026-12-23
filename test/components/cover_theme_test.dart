import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rockserwis_podcaster/utils/app_theme_data.dart';

void main() {
  // CoverTheme animates from the neutral theme to the cover's one.
  for (final neutral in [lightTheme, darkTheme]) {
    testWidgets('animates to a cover theme (${neutral.brightness.name})', (
      tester,
    ) async {
      final tinted = buildAppTheme(
        ColorScheme.fromSeed(
          seedColor: Colors.red,
          brightness: neutral.brightness,
        ),
      );
      late ThemeData current;

      Future<void> pump(ThemeData theme) => tester.pumpWidget(
        MaterialApp(
          theme: neutral,
          home: AnimatedTheme(
            data: theme,
            child: Builder(
              builder: (context) {
                current = Theme.of(context);
                return const SizedBox();
              },
            ),
          ),
        ),
      );

      await pump(neutral);
      await pump(tinted);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);

      await tester.pumpAndSettle();
      expect(
        current.colorScheme.primaryContainer,
        tinted.colorScheme.primaryContainer,
      );
    });
  }
}
