import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';

import '../domain/app_settings.dart';
import '../domain/workout.dart';
import 'filled_input_border.dart';
import 'palette.dart';

const _font = 'Inter';

/// Zaokrąglenie kart i pól.
const cardRadius = 24.0;
const fieldRadius = 16.0;

/// Zaokrąglenie okna wysuwanego od dołu.
const sheetBorderRadius = BorderRadius.vertical(top: Radius.circular(28));

/// Margines treści od krawędzi ekranu.
const screenPadding = 16.0;

/// Wyróżnienie części treningu: główna ma kolor akcji, a rozgrzewka jest
/// szara, podobnie jak w planach PDF.
Color phaseColor(ColorScheme colors, WorkoutPhase phase) => switch (phase) {
  WorkoutPhase.warmUp => colors.onSurfaceVariant,
  WorkoutPhase.main => colors.tertiary,
};

/// Motyw aplikacji dla wybranego wyglądu.
///
/// Jeden kolor oznacza główną akcję, drugi czas i to, co już zrobione. Reszta
/// jest spokojna, żeby nie odwracać uwagi od liczb. Kolory: [buildColors].
ThemeData buildTheme(
  AppStyle style, {
  AccentColor actions = AccentColor.orange,
  AccentColor timer = AccentColor.blue,
}) {
  final colors = buildColors(style, actions: actions, timer: timer);
  final texts = _textTheme(colors.onSurface);
  const pill = StadiumBorder();
  const buttonSize = Size(64, 52);
  final cardShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(cardRadius),
  );
  FilledInputBorder field([BorderSide side = BorderSide.none]) =>
      FilledInputBorder(
        borderRadius: BorderRadius.circular(fieldRadius),
        borderSide: side,
      );

  return ThemeData(
    colorScheme: colors,
    fontFamily: _font,
    // Te same odstępy na komputerze co na telefonie.
    visualDensity: VisualDensity.standard,
    textTheme: texts,
    scaffoldBackgroundColor: colors.surface,
    // Przejścia między ekranami z boku, tak jak na iPhonie.
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
        TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
      },
    ),
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: AppBarThemeData(
      backgroundColor: colors.surface,
      foregroundColor: colors.onSurface,
      centerTitle: true,
      titleTextStyle: texts.titleMedium,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: colors.surfaceContainer,
      clipBehavior: Clip.antiAlias,
      shape: cardShape,
    ),
    dividerTheme: DividerThemeData(
      color: colors.outlineVariant,
      thickness: 1,
      space: 1,
      indent: 18,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.surface,
      elevation: 0,
      height: 64,
      indicatorColor: Colors.transparent,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(size: 26, color: _tabColor(colors, states)),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) =>
            texts.labelSmall?.copyWith(color: _tabColor(colors, states)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: buttonSize,
        shape: pill,
        textStyle: texts.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.tertiary,
        textStyle: texts.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: colors.tertiary,
        textStyle: texts.labelLarge,
      ),
    ),
    listTileTheme: ListTileThemeData(
      titleTextStyle: texts.titleMedium,
      subtitleTextStyle: texts.bodyMedium?.copyWith(
        color: colors.onSurfaceVariant,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      // Długi opis nie może dotykać krawędzi karty.
      minVerticalPadding: 12,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? colors.primary
            : colors.outline,
      ),
      // Niewidoczna ikona wyrównuje wielkość kółka w obu położeniach.
      thumbIcon: const WidgetStatePropertyAll(
        Icon(Icons.circle, color: Colors.transparent),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: const CircleBorder(),
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? colors.secondary
            : Colors.transparent,
      ),
      checkColor: WidgetStatePropertyAll(colors.onSecondary),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.surfaceContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titleTextStyle: texts.titleLarge,
      contentTextStyle: texts.bodyLarge,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: style.isDark
          ? colors.surfaceContainerHighest
          : colors.surfaceContainer,
      elevation: 6,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(fieldRadius),
      ),
      textStyle: texts.bodyLarge,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.surfaceContainer,
      dragHandleColor: colors.outline,
      shape: const RoundedRectangleBorder(borderRadius: sheetBorderRadius),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(fieldRadius),
      ),
      contentTextStyle: texts.bodyMedium?.copyWith(
        color: colors.onInverseSurface,
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: colors.secondary),
    expansionTileTheme: ExpansionTileThemeData(
      textColor: colors.onSurface,
      iconColor: colors.onSurfaceVariant,
      collapsedIconColor: colors.onSurfaceVariant,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: colors.secondary,
      selectionHandleColor: colors.secondary,
      selectionColor: colors.secondary.withValues(alpha: 0.3),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: colors.surfaceContainer,
      border: field(),
      enabledBorder: field(),
      focusedBorder: field(BorderSide(color: colors.secondary, width: 2)),
      errorBorder: field(BorderSide(color: colors.error, width: 1.5)),
      focusedErrorBorder: field(BorderSide(color: colors.error, width: 2)),
      hintStyle: TextStyle(color: colors.outline),
      floatingLabelStyle: WidgetStateTextStyle.resolveWith(
        (states) => TextStyle(
          color: states.contains(WidgetState.error)
              ? colors.error
              : colors.onSurfaceVariant,
        ),
      ),
    ),
  );
}

Color _tabColor(ColorScheme colors, Set<WidgetState> states) =>
    states.contains(WidgetState.selected)
    ? colors.tertiary
    : colors.onSurfaceVariant;

/// Skala tekstu: od ogromnych liczb w treningu po drobne opisy.
///
/// Im większy napis, tym ciaśniejsze odstępy między literami.
TextTheme _textTheme(Color ink) {
  TextStyle style(
    double size,
    int weight, {
    double height = 1.25,
    bool isNumber = false,
  }) => TextStyle(
    fontFamily: _font,
    fontSize: size,
    fontWeight: FontWeight(weight),
    height: height,
    letterSpacing: size * (isNumber || size < 26 ? -0.01 : -0.028),
    // Cyfry tej samej szerokości nie skaczą przy odliczaniu.
    fontFeatures: isNumber ? const [FontFeature.tabularFigures()] : null,
    // Osobny krój Inter dla dużych napisów.
    fontVariations: [FontVariation.opticalSize(size.clamp(14, 32).toDouble())],
    color: ink,
  );
  return TextTheme(
    displayLarge: style(72, 750, height: 1, isNumber: true),
    displayMedium: style(52, 750, height: 1, isNumber: true),
    displaySmall: style(40, 750, height: 1, isNumber: true),
    headlineLarge: style(36, 800, height: 1.1),
    headlineMedium: style(34, 800, height: 1.1),
    headlineSmall: style(26, 750, height: 1.1),
    titleLarge: style(22, 700),
    titleMedium: style(17, 600),
    titleSmall: style(16, 650),
    bodyLarge: style(17, 400, height: 1.35),
    bodyMedium: style(15, 400, height: 1.35),
    bodySmall: style(14, 400, height: 1.35),
    labelLarge: style(17, 650),
    labelMedium: style(14, 500),
    labelSmall: style(12, 600),
  );
}
