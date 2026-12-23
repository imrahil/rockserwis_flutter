import 'package:material_ui/material_ui.dart';

/// The app is neutral on its own: podcast covers supply the colour, through
/// CoverTheme, which rebuilds the theme from a cover with [buildAppTheme].
final ThemeData lightTheme = buildAppTheme(_neutralScheme(Brightness.light));
final ThemeData darkTheme = buildAppTheme(_neutralScheme(Brightness.dark));

ColorScheme _neutralScheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: Colors.grey,
    brightness: brightness,
    dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
  );

  // Areas tinted by a cover use primaryContainer. Keep it a quiet surface
  // while the cover loads and for covers without any colour.
  return scheme.copyWith(
    primaryContainer: scheme.surfaceContainerHighest,
    onPrimaryContainer: scheme.onSurface,
  );
}

ThemeData buildAppTheme(ColorScheme scheme) {
  final base = ThemeData(colorScheme: scheme, useMaterial3: true);
  // With sizes: base.textTheme has only colours until Theme.of() adds them,
  // too late for the component themes below.
  final text = base.typography.englishLike.merge(base.textTheme);

  TextStyle? heading(TextStyle? style, {double weight = 700, double? width}) =>
      style?.copyWith(
        fontFamily: 'Archivo',
        fontWeight: weight >= 700 ? FontWeight.w700 : FontWeight.w600,
        fontVariations: [
          FontVariation('wght', weight),
          FontVariation('wdth', width ?? 100),
        ],
        letterSpacing: 0,
      );

  final textTheme = text.copyWith(
    displaySmall: heading(text.displaySmall, weight: 800, width: 110),
    headlineLarge: heading(text.headlineLarge, weight: 800, width: 110),
    headlineMedium: heading(text.headlineMedium, weight: 800, width: 110),
    headlineSmall: heading(text.headlineSmall, weight: 750, width: 105),
    titleLarge: heading(text.titleLarge, weight: 750, width: 105),
    titleMedium: heading(text.titleMedium, weight: 650),
    titleSmall: heading(text.titleSmall, weight: 650),
  );

  final fieldBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide.none,
  );

  return base.copyWith(
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      titleTextStyle: textTheme.titleLarge?.copyWith(color: scheme.onSurface),
      scrolledUnderElevation: 0,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface,
      indicatorColor: scheme.surfaceContainerHighest,
      height: 72,
    ),
    tabBarTheme: TabBarThemeData(
      labelStyle: textTheme.titleSmall,
      unselectedLabelStyle: textTheme.titleSmall,
      dividerColor: Colors.transparent,
    ),
    searchBarTheme: SearchBarThemeData(
      elevation: const WidgetStatePropertyAll(0),
      backgroundColor: WidgetStatePropertyAll(scheme.surfaceContainerHigh),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        textStyle: textTheme.titleMedium,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHigh,
      border: fieldBorder,
      enabledBorder: fieldBorder,
      focusedBorder: fieldBorder.copyWith(
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
      errorBorder: fieldBorder.copyWith(
        borderSide: BorderSide(color: scheme.error),
      ),
      focusedErrorBorder: fieldBorder.copyWith(
        borderSide: BorderSide(color: scheme.error, width: 2),
      ),
    ),
  );
}
