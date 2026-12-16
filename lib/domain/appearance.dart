/// Motyw, czyli kolory tła, kart i tekstu.
enum AppStyle {
  light('Jasny', isDark: false),
  sand('Piaskowy', isDark: false),
  graphite('Grafitowy', isDark: true),
  black('Czarny', isDark: true);

  const AppStyle(this.label, {required this.isDark});

  final String label;
  final bool isDark;
}

/// Kolory do wyboru w palecie. Same odcienie zależą od motywu, więc są
/// w warstwie interfejsu.
enum AccentColor {
  orange('Pomarańczowy'),
  yellow('Żółty'),
  lime('Limonkowy'),
  green('Zielony'),
  mint('Miętowy'),
  cyan('Turkusowy'),
  blue('Niebieski'),
  indigo('Indygo'),
  violet('Fioletowy'),
  pink('Różowy'),
  red('Czerwony'),
  mono('Czarno-biały');

  const AccentColor(this.label);

  final String label;
}

/// Wygląd aplikacji wybrany przez użytkownika. Niezmienny: zmiana to nowy
/// obiekt.
class Appearance {
  const Appearance({
    this.style,
    this.actions = AccentColor.orange,
    this.timer = AccentColor.blue,
  });

  /// Wybrany motyw; `null` oznacza dopasowanie do ustawienia systemu.
  final AppStyle? style;

  /// Kolor przycisków, superserii i postępu.
  final AccentColor actions;

  /// Kolor odliczania, RIR i zapisanych serii.
  final AccentColor timer;

  bool get followsSystem => style == null;

  /// Motyw, który widać na ekranie.
  AppStyle styleFor({required bool systemIsDark}) =>
      style ?? (systemIsDark ? AppStyle.black : AppStyle.light);

  Appearance withStyle(AppStyle? style) =>
      Appearance(style: style, actions: actions, timer: timer);

  Appearance withActions(AccentColor color) =>
      Appearance(style: style, actions: color, timer: timer);

  Appearance withTimer(AccentColor color) =>
      Appearance(style: style, actions: actions, timer: color);

  @override
  bool operator ==(Object other) =>
      other is Appearance &&
      other.style == style &&
      other.actions == actions &&
      other.timer == timer;

  @override
  int get hashCode => Object.hash(style, actions, timer);
}
