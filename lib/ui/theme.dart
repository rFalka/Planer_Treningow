import 'package:material_ui/material_ui.dart';

import '../domain/workout.dart';

/// Kolory z planów treningowych w PDF.
abstract final class PlanColors {
  /// Wiersz nagłówka tabeli.
  static const header = Color(0xFF999999);

  /// Nazwy bloków i ćwiczeń rozgrzewki.
  static const warmUp = Color(0xFFCCCCCC);

  /// Nazwy ćwiczeń głównych.
  static const main = Color(0xFFF6B26B);

  /// Linki do ćwiczeń.
  static const link = Color(0xFF1155CC);
}

/// Tło nazwy ćwiczenia, takie jak w planie: szare w rozgrzewce, pomarańczowe
/// w części głównej. W obu motywach tekst na nim jest czarny.
Color phaseColor(WorkoutPhase phase) => switch (phase) {
  WorkoutPhase.warmUp => PlanColors.warmUp,
  WorkoutPhase.main => PlanColors.main,
};

/// Motyw aplikacji.
///
/// Pomarańczowy (`primary`) oznacza główne akcje, a niebieski (`secondary`)
/// czas i przyciski tekstowe. Pomarańczowy jest tylko tłem, bo jako kolor
/// tekstu na białym byłby nieczytelny.
ThemeData buildTheme(Brightness brightness) {
  final isLight = brightness == Brightness.light;
  final colors =
      ColorScheme.fromSeed(
        seedColor: PlanColors.header,
        brightness: brightness,
        // Neutralne szarości zamiast odcieni wyliczonych z koloru.
        dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
      ).copyWith(
        primary: PlanColors.main,
        onPrimary: Colors.black,
        secondary: isLight ? PlanColors.link : const Color(0xFF8AB4F8),
        onSecondary: isLight ? Colors.white : Colors.black,
        secondaryContainer: isLight
            ? const Color(0xFFD6E2F7)
            : const Color(0xFF1B3A6B),
        onSecondaryContainer: isLight
            ? const Color(0xFF0B3A8C)
            : const Color(0xFFD6E2F7),
        surface: isLight ? Colors.white : null,
        // Przycisk „Cofnij” na pasku komunikatu, który ma odwrócone kolory.
        inversePrimary: isLight ? PlanColors.main : PlanColors.link,
      );
  final bar = isLight ? PlanColors.header : colors.surfaceContainerHigh;

  return ThemeData(
    colorScheme: colors,
    appBarTheme: AppBarThemeData(
      backgroundColor: bar,
      foregroundColor: colors.onSurface,
      // Bez zmiany koloru paska przy przewijaniu.
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: colors.surfaceContainer,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.surfaceContainer,
      indicatorColor: colors.primary,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? colors.onPrimary
              : colors.onSurfaceVariant,
        ),
      ),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: colors.onSurface,
      unselectedLabelColor: colors.onSurface,
      indicatorColor: colors.onSurface,
      indicatorSize: TabBarIndicatorSize.tab,
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: colors.secondary),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(foregroundColor: colors.secondary),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: colors.secondary,
      circularTrackColor: colors.surfaceContainerHighest,
    ),
    expansionTileTheme: ExpansionTileThemeData(
      textColor: colors.onSurface,
      iconColor: colors.onSurface,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: colors.secondary,
      selectionHandleColor: colors.secondary,
      selectionColor: colors.secondaryContainer,
    ),
    inputDecorationTheme: InputDecorationThemeData(
      border: const OutlineInputBorder(),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: colors.secondary, width: 2),
      ),
      isDense: true,
      floatingLabelStyle: WidgetStateTextStyle.resolveWith(
        (states) => TextStyle(
          color: states.contains(WidgetState.error)
              ? colors.error
              : states.contains(WidgetState.focused)
              ? colors.secondary
              : colors.onSurfaceVariant,
        ),
      ),
    ),
  );
}
