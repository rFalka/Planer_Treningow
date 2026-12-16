import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';

import '../domain/workout.dart';
import 'filled_input_border.dart';

/// Pomarańczowy z planów treningowych, trochę żywszy, żeby był wyraźny także
/// na czarnym tle.
const _orange = Color(0xFFFFA033);

const _font = 'Inter';

/// Zaokrąglenie kart i pól.
const cardRadius = 24.0;
const fieldRadius = 16.0;

/// Margines treści od krawędzi ekranu.
const screenPadding = 16.0;

/// Wyróżnienie części treningu: główna jest pomarańczowa, a rozgrzewka szara,
/// tak jak w planach PDF.
Color phaseColor(ColorScheme colors, WorkoutPhase phase) => switch (phase) {
  WorkoutPhase.warmUp => colors.onSurfaceVariant,
  WorkoutPhase.main => colors.tertiary,
};

/// Motyw aplikacji w dwóch wersjach: jasnej i ciemnej.
///
/// Jeden kolor oznacza główną akcję: pomarańczowy (`primary`, a jako kolor
/// tekstu `tertiary`). Niebieski (`secondary`) oznacza czas i to, co już
/// zrobione. Reszta jest czarno-szara, żeby nie odwracać uwagi od liczb.
ThemeData buildTheme(Brightness brightness) {
  final isLight = brightness == Brightness.light;
  final ink = isLight ? const Color(0xFF1C1C1E) : Colors.white;
  final card = isLight ? Colors.white : const Color(0xFF1C1C1E);
  final raised = isLight ? const Color(0xFFE5E5EA) : const Color(0xFF2C2C2E);
  final colors = ColorScheme(
    brightness: brightness,
    primary: _orange,
    onPrimary: Colors.black,
    secondary: isLight ? const Color(0xFF0B63CE) : const Color(0xFF6AB4FF),
    onSecondary: isLight ? Colors.white : Colors.black,
    secondaryContainer: raised,
    onSecondaryContainer: ink,
    tertiary: isLight ? const Color(0xFFA34700) : _orange,
    onTertiary: isLight ? Colors.white : Colors.black,
    error: isLight ? const Color(0xFFC4231C) : const Color(0xFFFF8A80),
    onError: isLight ? Colors.white : Colors.black,
    surface: isLight ? const Color(0xFFF2F2F7) : Colors.black,
    onSurface: ink,
    onSurfaceVariant: isLight
        ? const Color(0xFF5F5F64)
        : const Color(0xFFA1A1A6),
    surfaceContainerLow: card,
    surfaceContainer: card,
    surfaceContainerHigh: card,
    surfaceContainerHighest: raised,
    outline: isLight ? const Color(0xFF8E8E93) : const Color(0xFF636366),
    outlineVariant: isLight ? const Color(0xFFE0E0E5) : const Color(0xFF38383A),
    inverseSurface: isLight ? const Color(0xFF1C1C1E) : const Color(0xFFE5E5EA),
    onInverseSurface: isLight ? Colors.white : Colors.black,
    inversePrimary: isLight ? _orange : const Color(0xFFA34700),
  );
  final texts = _textTheme(ink);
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
      color: isLight ? card : raised,
      elevation: 6,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(fieldRadius),
      ),
      textStyle: texts.bodyLarge,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.surfaceContainer,
      dragHandleColor: colors.outline,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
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
              : states.contains(WidgetState.focused)
              ? colors.secondary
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
