import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../domain/app_settings.dart';

/// Kolory tła, kart i tekstu jednego motywu.
typedef _Base = ({
  Color surface,
  Color card,
  Color raised,
  Color selected,
  Color ink,
  Color muted,
  Color line,
  Color faint,
});

_Base _baseOf(AppStyle style) => switch (style) {
  AppStyle.light => (
    surface: const Color(0xFFF2F2F7),
    card: Colors.white,
    raised: const Color(0xFFE5E5EA),
    selected: Colors.white,
    ink: const Color(0xFF1C1C1E),
    muted: const Color(0xFF5F5F64),
    line: const Color(0xFFE0E0E5),
    faint: const Color(0xFF77777C),
  ),
  AppStyle.sand => (
    surface: const Color(0xFFF3EDE1),
    card: const Color(0xFFFFFCF5),
    raised: const Color(0xFFE7DECC),
    selected: const Color(0xFFFFFCF5),
    ink: const Color(0xFF2B241C),
    muted: const Color(0xFF655A4B),
    line: const Color(0xFFE8DFCF),
    faint: const Color(0xFF7D715F),
  ),
  AppStyle.graphite => (
    surface: const Color(0xFF1B1D21),
    card: const Color(0xFF282B31),
    raised: const Color(0xFF383C44),
    selected: const Color(0xFF585E69),
    ink: const Color(0xFFF3F4F6),
    muted: const Color(0xFFB0B5BD),
    line: const Color(0xFF3C4048),
    faint: const Color(0xFF878D97),
  ),
  AppStyle.black => (
    surface: Colors.black,
    card: const Color(0xFF1C1C1E),
    raised: const Color(0xFF2C2C2E),
    selected: const Color(0xFF5A5A5F),
    ink: Colors.white,
    muted: const Color(0xFFA1A1A6),
    line: const Color(0xFF38383A),
    faint: const Color(0xFF7C7C80),
  ),
};

/// Odcień koloru z palety: na ciemnym tle jaśniejszy niż na jasnym.
Color accentShade(AccentColor color, {required bool isDark}) {
  final (onLight, onDark) = switch (color) {
    AccentColor.orange => (0xFFFFA033, 0xFFFFA033),
    AccentColor.yellow => (0xFFFFCC1F, 0xFFFFD23F),
    AccentColor.lime => (0xFFA9D334, 0xFFB8E04A),
    AccentColor.green => (0xFF34B95C, 0xFF4CD471),
    AccentColor.mint => (0xFF2FB89D, 0xFF4FDCC0),
    AccentColor.cyan => (0xFF0E8A9C, 0xFF45D0E0),
    AccentColor.blue => (0xFF0B63CE, 0xFF6AB4FF),
    AccentColor.indigo => (0xFF4B4BD3, 0xFF9C9DFF),
    AccentColor.violet => (0xFF8438D3, 0xFFC191FF),
    AccentColor.pink => (0xFFCC2A7B, 0xFFFF8AC4),
    AccentColor.red => (0xFFCB2F27, 0xFFFF7A70),
    AccentColor.mono => (0xFF1C1C1E, 0xFFF2F2F7),
    // Beżowy i oliwkowy mają dokładnie te odcienie, które podał autor.
    AccentColor.beige => (0xFFC4A484, 0xFFC4A484),
    AccentColor.olive => (0xFF7B8108, 0xFF7B8108),
    AccentColor.sage => (0xFF5F9476, 0xFF93C7A6),
    AccentColor.steel => (0xFF4F7698, 0xFF92B7D8),
    AccentColor.plum => (0xFF8A3B6E, 0xFFDB97C3),
    AccentColor.terracotta => (0xFFBF5B33, 0xFFEB916B),
  };
  return Color(isDark ? onDark : onLight);
}

/// Kontrast według WCAG: od 1 (brak) do 21 (czarny na białym).
double contrast(Color a, Color b) {
  final lights = [a.computeLuminance(), b.computeLuminance()]..sort();
  return (lights.last + 0.05) / (lights.first + 0.05);
}

/// Kolor napisu na wypełnionym przycisku: biały, o ile jest czytelny.
Color inkOn(Color fill) =>
    contrast(Colors.white, fill) >= 4.5 ? Colors.white : Colors.black;

/// Najbliższy odcień [color], który ma na [backgrounds] kontrast co najmniej
/// [minimum]. Dzięki temu żaden wybór z palety nie daje nieczytelnego tekstu.
Color readable(
  Color color, {
  required List<Color> backgrounds,
  required double minimum,
}) {
  final goesLighter = backgrounds.first.computeLuminance() < 0.2;
  var shade = HSLColor.fromColor(color);
  while (backgrounds.any((back) => contrast(shade.toColor(), back) < minimum)) {
    final lightness = shade.lightness + (goesLighter ? 0.01 : -0.01);
    if (lightness <= 0 || lightness >= 1) break;
    shade = shade.withLightness(lightness);
  }
  return shade.toColor();
}

/// Odcienie [color] dla [count] rzeczy, które mają swoją kolejność, np.
/// kolejnych treningów: od ledwie widocznego na tle [on] do najmocniejszego.
///
/// Każdy następny ma kontrast z tłem większy tyle samo razy, więc sąsiednie
/// różnią się równo także w ciemnym motywie.
List<Color> shadesOf(Color color, {required Color on, required int count}) {
  const least = 2.0;
  final strongest = readable(color, backgrounds: [on], minimum: least * 4);
  final growth = contrast(strongest, on) / least;
  Color shadeWith(double minimum) {
    for (var share = 0.0; share < 1; share += 0.01) {
      final shade = Color.lerp(on, strongest, share)!;
      if (contrast(shade, on) >= minimum) return shade;
    }
    return strongest;
  }

  return [
    for (var index = 1; index < count; index++)
      shadeWith(least * math.pow(growth, (index - 1) / (count - 1))),
    strongest,
  ];
}

/// Wszystkie kolory aplikacji dla wybranego wyglądu.
///
/// `primary` to wypełnienie przycisków, a `tertiary` ten sam kolor w wersji
/// czytelnej jako tekst. `secondary` oznacza czas i to, co już zrobione.
/// `surfaceBright` to wybrana pozycja przełącznika.
ColorScheme buildColors(
  AppStyle style, {
  AccentColor actions = AccentColor.orange,
  AccentColor timer = AccentColor.blue,
}) {
  final isDark = style.isDark;
  final base = _baseOf(style);
  final backgrounds = [base.surface, base.card];
  final fill = accentShade(actions, isDark: isDark);
  // Krąg i obwódki to grafika, dla której wystarczy niższy próg.
  final time = readable(
    accentShade(timer, isDark: isDark),
    backgrounds: backgrounds,
    minimum: 3,
  );
  final inverse = isDark ? const Color(0xFFE5E5EA) : const Color(0xFF1C1C1E);
  return ColorScheme(
    brightness: isDark ? Brightness.dark : Brightness.light,
    primary: fill,
    onPrimary: inkOn(fill),
    secondary: time,
    onSecondary: inkOn(time),
    secondaryContainer: base.raised,
    onSecondaryContainer: base.ink,
    tertiary: readable(fill, backgrounds: backgrounds, minimum: 4.5),
    onTertiary: base.surface,
    error: isDark ? const Color(0xFFFF8A80) : const Color(0xFFB8201A),
    onError: isDark ? Colors.black : Colors.white,
    surface: base.surface,
    onSurface: base.ink,
    onSurfaceVariant: base.muted,
    surfaceBright: base.selected,
    surfaceContainerLow: base.card,
    surfaceContainer: base.card,
    surfaceContainerHigh: base.card,
    surfaceContainerHighest: base.raised,
    outline: base.faint,
    outlineVariant: base.line,
    inverseSurface: inverse,
    onInverseSurface: isDark ? Colors.black : Colors.white,
    inversePrimary: readable(
      accentShade(actions, isDark: !isDark),
      backgrounds: [inverse],
      minimum: 4.5,
    ),
  );
}
