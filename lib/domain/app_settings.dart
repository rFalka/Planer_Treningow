import 'strength_model.dart';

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

/// Sposób szacowania 1RM wybrany w ustawieniach.
enum EstimateMethod {
  classic('Klasyczny'),
  experimental('Eksperymentalny');

  const EstimateMethod(this.label);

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
    this.estimateMethod = EstimateMethod.classic,
    this.reserveCorrection = defaultReserveCorrection,
    this.suggestsWeights = true,
  });

  /// Poprawka RIR z metaanalizy Halperina 2022: ludzie średnio zaniżają
  /// zapas o ok. 1 powtórzenie.
  static const defaultReserveCorrection = 1.0;
  static const maxReserveCorrection = 3.0;
  static const reserveCorrectionStep = 0.5;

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

  /// Model szacowania 1RM w zakładce Postępy. Domyślnie klasyczny, dopóki
  /// eksperymentalny nie pokaże przewagi na danych użytkownika.
  final EstimateMethod estimateMethod;

  /// Ile powtórzeń model eksperymentalny dolicza do wpisanego RIR.
  final double reserveCorrection;

  /// Czy asystent podpowiada ciężar i cel powtórzeń na trening. Gdy jest
  /// wyłączony, ciężar idzie z poprzedniego razu, a skok tylko wtedy, gdy
  /// poprzednio wszystkie serie były na górze zakresu, jak przed wersją
  /// 0.2.1.
  final bool suggestsWeights;

  /// Model eksperymentalny z poprawką z ustawień, także gdy wybrany jest
  /// klasyczny: służy do porównania trafności.
  ExperimentalModel get experimentalModel =>
      ExperimentalModel(reserveCorrection: reserveCorrection);

  /// Model wybrany w ustawieniach.
  OneRepMaxModel get oneRepMaxModel => switch (estimateMethod) {
    EstimateMethod.classic => const ClassicModel(),
    EstimateMethod.experimental => experimentalModel,
  };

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

  AppSettings withSuggestsWeights(bool value) => _copy(suggestsWeights: value);

  AppSettings withEstimateMethod(EstimateMethod method) =>
      _copy(estimateMethod: method);

  /// Poprawka zaokrąglona do kroku 0,5 i ograniczona do 0–3 powtórzeń.
  AppSettings withReserveCorrection(double correction) => _copy(
    reserveCorrection:
        ((correction / reserveCorrectionStep).round() * reserveCorrectionStep)
            .clamp(0.0, maxReserveCorrection),
  );

  /// Domyślny wygląd bez zmiany pozostałych ustawień.
  AppSettings withDefaultAppearance() => AppSettings(
    keepScreenOn: keepScreenOn,
    authorName: authorName,
    estimateMethod: estimateMethod,
    reserveCorrection: reserveCorrection,
    suggestsWeights: suggestsWeights,
  );

  /// Motyw przychodzi jako funkcja, bo `null` też jest wyborem.
  AppSettings _copy({
    AppStyle? Function()? style,
    AccentColor? actions,
    AccentColor? timer,
    bool? keepScreenOn,
    String? authorName,
    EstimateMethod? estimateMethod,
    double? reserveCorrection,
    bool? suggestsWeights,
  }) => AppSettings(
    style: style == null ? this.style : style(),
    actions: actions ?? this.actions,
    timer: timer ?? this.timer,
    keepScreenOn: keepScreenOn ?? this.keepScreenOn,
    authorName: authorName ?? this.authorName,
    estimateMethod: estimateMethod ?? this.estimateMethod,
    reserveCorrection: reserveCorrection ?? this.reserveCorrection,
    suggestsWeights: suggestsWeights ?? this.suggestsWeights,
  );

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.style == style &&
      other.actions == actions &&
      other.timer == timer &&
      other.keepScreenOn == keepScreenOn &&
      other.authorName == authorName &&
      other.estimateMethod == estimateMethod &&
      other.reserveCorrection == reserveCorrection &&
      other.suggestsWeights == suggestsWeights;

  @override
  int get hashCode => Object.hash(
    style,
    actions,
    timer,
    keepScreenOn,
    authorName,
    estimateMethod,
    reserveCorrection,
    suggestsWeights,
  );
}
