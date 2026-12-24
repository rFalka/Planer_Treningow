import 'heart_rate_zones.dart';
import 'intensity_targets.dart';
import 'language.dart';
import 'recording/workout_scheme.dart';
import 'result_sharing.dart';
import 'stair_machine.dart';
import 'strength_model.dart';

/// Motyw, czyli kolory tła, kart i tekstu.
enum AppStyle {
  light('Jasny', 'Light', isDark: false),
  sand('Piaskowy', 'Sand', isDark: false),
  graphite('Grafitowy', 'Graphite', isDark: true),
  black('Czarny', 'Black', isDark: true);

  const AppStyle(this._polish, this._english, {required this.isDark});

  final String _polish;
  final String _english;

  String get label => tr(_polish, _english);
  final bool isDark;
}

/// Kolory do wyboru w palecie. Same odcienie zależą od motywu, więc są
/// w warstwie interfejsu.
enum AccentColor {
  orange('Pomarańczowy', 'Orange'),
  yellow('Żółty', 'Yellow'),
  lime('Limonkowy', 'Lime'),
  green('Zielony', 'Green'),
  mint('Miętowy', 'Mint'),
  cyan('Turkusowy', 'Turquoise'),
  blue('Niebieski', 'Blue'),
  indigo('Indygo', 'Indigo'),
  violet('Fioletowy', 'Violet'),
  pink('Różowy', 'Pink'),
  red('Czerwony', 'Red'),
  mono('Czarno-biały', 'Black and white'),
  beige('Beżowy', 'Beige'),
  olive('Oliwkowy', 'Olive'),
  sage('Szałwiowy', 'Sage'),
  steel('Stalowy', 'Steel blue'),
  plum('Śliwkowy', 'Plum'),
  terracotta('Ceglasty', 'Terracotta');

  const AccentColor(this._polish, this._english);

  final String _polish;
  final String _english;

  String get label => tr(_polish, _english);
}

/// Sposób szacowania 1RM wybrany w ustawieniach.
enum EstimateMethod {
  classic('Klasyczny', 'Classic'),
  experimental('Eksperymentalny', 'Experimental');

  const EstimateMethod(this._polish, this._english);

  final String _polish;
  final String _english;

  String get label => tr(_polish, _english);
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
    this.correctsSets = true,
    this.showsSignals = true,
    this.lighterWeekFrom,
    this.preparations = const {},
    this.missingPlates = const {},
    this.language,
    this.showsClients = false,
    this.resultSharing = const ResultSharing.none(),
    this.heartRateZones,
    this.thresholdPower,
    this.stairMachine,
    this.schemes = const [],
  });

  /// Czas na wejście w pozycję przed ćwiczeniem na czas, dopóki użytkownik
  /// go nie zmieni.
  static const defaultPreparation = Duration(seconds: 10);
  static const maxPreparation = Duration(seconds: 60);
  static const preparationStep = Duration(seconds: 5);

  /// Lżejszy tydzień trwa 7 dni od włączenia.
  static const lighterWeekLength = Duration(days: 7);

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

  /// Podpis w udostępnianych planach i w wynikach dla trenera, np. „Jan
  /// Kubasiak”; pusty, dopóki użytkownik go nie poda.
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

  /// Czy po serii wyraźnie lżejszej albo cięższej niż w planie pojawia się
  /// propozycja na następną serię.
  final bool correctsSets;

  /// Czy podsumowanie po treningu pokazuje sygnały asystenta: zastój,
  /// spadek, kalibrację RIR i powrót po przerwie.
  final bool showsSignals;

  /// Kiedy włączono lżejszy tydzień; `null`, gdy nie trwa.
  final DateTime? lighterWeekFrom;

  /// Czas na przygotowanie zmieniony dla poszczególnych ćwiczeń, według
  /// nazwy. Plank potrzebuje go mniej niż krzyż na kółkach.
  final Map<String, Duration> preparations;

  /// Talerze w kilogramach, których nie ma siłownia użytkownika. Puste na
  /// początku, więc kalkulator liczy ze wszystkimi.
  final Set<double> missingPlates;

  /// Wybrany język; `null` oznacza język telefonu.
  final Language? language;

  /// Czy widać zakładkę „Podopieczni”. Potrzebuje jej tylko trener, więc
  /// domyślnie jej nie ma; włącza się też sama po wklejeniu wyników.
  final bool showsClients;

  /// Wysyłanie wyników trenerowi: zgody i to, co już poszło.
  final ResultSharing resultSharing;

  /// Strefy tętna ćwiczącego; `null`, dopóki ich nie poda. Plan mówi wtedy
  /// tylko „Z2”, bez zakresu tętna.
  final HeartRateZones? heartRateZones;

  /// Moc progowa (FTP) w watach; `null`, dopóki ćwiczący jej nie poda. Plan
  /// mówi wtedy tylko „90% FTP”, bez watów.
  final int? thresholdPower;

  /// Schody z siłowni użytkownika; `null`, gdy ich nie wybrał. Bez nich nie
  /// da się policzyć przewyższenia.
  final StairMachine? stairMachine;

  /// Własne schematy treningu do analizy plików z zegarka, od najnowszego.
  final List<WorkoutScheme> schemes;

  /// Wartości, z których plan pokazuje zakres tętna i waty.
  IntensityTargets get intensityTargets =>
      IntensityTargets(zones: heartRateZones, thresholdPower: thresholdPower);

  /// Język aplikacji na telefonie ustawionym na [systemCode], np. „pl”.
  Language languageFor(String systemCode) =>
      language ?? Language.forSystem(systemCode);

  /// Czas na przygotowanie przed ćwiczeniem [exerciseName].
  Duration preparationFor(String exerciseName) =>
      preparations[exerciseName] ?? defaultPreparation;

  /// Koniec lżejszego tygodnia; `null`, gdy nie był włączony.
  DateTime? get lighterWeekUntil => lighterWeekFrom?.add(lighterWeekLength);

  /// Czy w chwili [now] trwa lżejszy tydzień.
  bool isLighterWeek(DateTime now) {
    final until = lighterWeekUntil;
    return until != null &&
        !now.isBefore(lighterWeekFrom!) &&
        now.isBefore(until);
  }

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

  AppSettings withCorrectsSets(bool value) => _copy(correctsSets: value);

  AppSettings withShowsSignals(bool value) => _copy(showsSignals: value);

  /// Lżejszy tydzień od [from]; `null` go kończy.
  AppSettings withLighterWeekFrom(DateTime? from) =>
      _copy(lighterWeekFrom: () => from);

  /// `null` wraca do języka telefonu.
  AppSettings withLanguage(Language? language) =>
      _copy(language: () => language);

  AppSettings withShowsClients(bool value) => _copy(showsClients: value);

  AppSettings withResultSharing(ResultSharing sharing) =>
      _copy(resultSharing: sharing);

  AppSettings withHeartRateZones(HeartRateZones? zones) =>
      _copy(heartRateZones: () => zones);

  AppSettings withThresholdPower(int? power) => _copy(
    thresholdPower: () =>
        power == null ? null : IntensityTargets.checkPower(power),
  );

  AppSettings withStairMachine(StairMachine? machine) =>
      _copy(stairMachine: () => machine);

  /// Zapamiętuje [scheme] w miejsce starego o tej samej nazwie.
  AppSettings withScheme(WorkoutScheme scheme) => _copy(
    schemes: [
      scheme,
      for (final other in schemes)
        if (other.name != scheme.name) other,
    ],
  );

  AppSettings withoutScheme(WorkoutScheme scheme) => _copy(
    schemes: [
      for (final other in schemes)
        if (other != scheme) other,
    ],
  );

  /// Przygotowanie dla [exerciseName], ograniczone do 0–60 s. Domyślnego nie
  /// zapisuje, żeby lista miała tylko zmienione ćwiczenia.
  AppSettings withPreparationFor(String exerciseName, Duration preparation) {
    final seconds = preparation.inSeconds.clamp(0, maxPreparation.inSeconds);
    return _copy(
      preparations: {
        for (final entry in preparations.entries)
          if (entry.key != exerciseName) entry.key: entry.value,
        if (seconds != defaultPreparation.inSeconds)
          exerciseName: Duration(seconds: seconds),
      },
    );
  }

  AppSettings withMissingPlates(Set<double> plates) =>
      _copy(missingPlates: plates);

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
    correctsSets: correctsSets,
    showsSignals: showsSignals,
    lighterWeekFrom: lighterWeekFrom,
    preparations: preparations,
    missingPlates: missingPlates,
    language: language,
    showsClients: showsClients,
    resultSharing: resultSharing,
    heartRateZones: heartRateZones,
    thresholdPower: thresholdPower,
    stairMachine: stairMachine,
    schemes: schemes,
  );

  /// Pola, w których `null` też jest wyborem, np. motyw i język, przychodzą
  /// jako funkcje.
  AppSettings _copy({
    AppStyle? Function()? style,
    AccentColor? actions,
    AccentColor? timer,
    bool? keepScreenOn,
    String? authorName,
    EstimateMethod? estimateMethod,
    double? reserveCorrection,
    bool? suggestsWeights,
    bool? correctsSets,
    bool? showsSignals,
    DateTime? Function()? lighterWeekFrom,
    Map<String, Duration>? preparations,
    Set<double>? missingPlates,
    Language? Function()? language,
    bool? showsClients,
    ResultSharing? resultSharing,
    HeartRateZones? Function()? heartRateZones,
    int? Function()? thresholdPower,
    StairMachine? Function()? stairMachine,
    List<WorkoutScheme>? schemes,
  }) => AppSettings(
    style: style == null ? this.style : style(),
    actions: actions ?? this.actions,
    timer: timer ?? this.timer,
    keepScreenOn: keepScreenOn ?? this.keepScreenOn,
    authorName: authorName ?? this.authorName,
    estimateMethod: estimateMethod ?? this.estimateMethod,
    reserveCorrection: reserveCorrection ?? this.reserveCorrection,
    suggestsWeights: suggestsWeights ?? this.suggestsWeights,
    correctsSets: correctsSets ?? this.correctsSets,
    showsSignals: showsSignals ?? this.showsSignals,
    lighterWeekFrom: lighterWeekFrom == null
        ? this.lighterWeekFrom
        : lighterWeekFrom(),
    preparations: preparations ?? this.preparations,
    missingPlates: missingPlates ?? this.missingPlates,
    language: language == null ? this.language : language(),
    showsClients: showsClients ?? this.showsClients,
    resultSharing: resultSharing ?? this.resultSharing,
    heartRateZones: heartRateZones == null
        ? this.heartRateZones
        : heartRateZones(),
    thresholdPower: thresholdPower == null
        ? this.thresholdPower
        : thresholdPower(),
    stairMachine: stairMachine == null ? this.stairMachine : stairMachine(),
    schemes: schemes ?? this.schemes,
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
      other.suggestsWeights == suggestsWeights &&
      other.correctsSets == correctsSets &&
      other.showsSignals == showsSignals &&
      other.lighterWeekFrom == lighterWeekFrom &&
      _sameEntries(other.preparations, preparations) &&
      other.missingPlates.length == missingPlates.length &&
      other.missingPlates.containsAll(missingPlates) &&
      other.language == language &&
      other.showsClients == showsClients &&
      other.resultSharing == resultSharing &&
      other.heartRateZones == heartRateZones &&
      other.thresholdPower == thresholdPower &&
      other.stairMachine == stairMachine &&
      other.schemes.length == schemes.length &&
      other.schemes.indexed.every((entry) => entry.$2 == schemes[entry.$1]);

  static bool _sameEntries(
    Map<String, Duration> first,
    Map<String, Duration> second,
  ) =>
      first.length == second.length &&
      first.entries.every((entry) => second[entry.key] == entry.value);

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
    correctsSets,
    showsSignals,
    lighterWeekFrom,
    Object.hashAllUnordered(preparations.keys),
    Object.hashAllUnordered(missingPlates),
    language,
    showsClients,
    resultSharing,
    heartRateZones,
    // Najwięcej, ile mieści `Object.hash`, to 20 wartości.
    Object.hash(thresholdPower, stairMachine),
    Object.hashAll(schemes),
  );
}
