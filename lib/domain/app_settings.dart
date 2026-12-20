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

/// Ustawienia aplikacji: wygląd i zachowanie w trakcie treningu.
/// Niezmienne: zmiana to nowy obiekt.
class AppSettings {
  const AppSettings({
    this.style,
    this.actions = AccentColor.orange,
    this.timer = AccentColor.blue,
    this.keepScreenOn = true,
    this.authorName = '',
  });

  /// Wybrany motyw; `null` oznacza dopasowanie do ustawienia systemu.
  final AppStyle? style;

  /// Kolor przycisków, superserii i postępu.
  final AccentColor actions;

  /// Kolor odliczania, RIR i zapisanych serii.
  final AccentColor timer;

  /// Czy ekran ma nie gasnąć w trakcie treningu. Domyślnie tak, bo przy
  /// zgaszonym ekranie telefon może nie dać sygnału końca przerwy.
  final bool keepScreenOn;

  /// Podpis w udostępnianych planach, np. „Jan Kubasiak”; pusty, dopóki
  /// użytkownik go nie poda.
  final String authorName;

  bool get followsSystem => style == null;

  /// Czy wygląd jest taki jak po instalacji.
  bool get hasDefaultAppearance => withDefaultAppearance() == this;

  /// Motyw, który widać na ekranie.
  AppStyle styleFor({required bool systemIsDark}) =>
      style ?? (systemIsDark ? AppStyle.black : AppStyle.light);

  AppSettings withStyle(AppStyle? style) => _copy(style: () => style);

  AppSettings withActions(AccentColor color) => _copy(actions: color);

  AppSettings withTimer(AccentColor color) => _copy(timer: color);

  AppSettings withKeepScreenOn(bool keep) => _copy(keepScreenOn: keep);

  AppSettings withAuthorName(String name) => _copy(authorName: name.trim());

  /// Domyślny wygląd bez zmiany pozostałych ustawień.
  AppSettings withDefaultAppearance() =>
      AppSettings(keepScreenOn: keepScreenOn, authorName: authorName);

  /// Motyw przychodzi jako funkcja, bo `null` też jest wyborem.
  AppSettings _copy({
    AppStyle? Function()? style,
    AccentColor? actions,
    AccentColor? timer,
    bool? keepScreenOn,
    String? authorName,
  }) => AppSettings(
    style: style == null ? this.style : style(),
    actions: actions ?? this.actions,
    timer: timer ?? this.timer,
    keepScreenOn: keepScreenOn ?? this.keepScreenOn,
    authorName: authorName ?? this.authorName,
  );

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.style == style &&
      other.actions == actions &&
      other.timer == timer &&
      other.keepScreenOn == keepScreenOn &&
      other.authorName == authorName;

  @override
  int get hashCode =>
      Object.hash(style, actions, timer, keepScreenOn, authorName);
}
