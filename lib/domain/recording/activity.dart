import '../endurance_equipment.dart';
import '../formatting.dart';
import '../language.dart';

/// Rodzaj treningu zapisany przez zegarek.
enum Activity {
  running,
  treadmill,
  walking,
  hiking,
  cycling,
  indoorCycling,
  rowing,
  stairs,
  elliptical,
  swimming,
  skiing,
  strength,
  other;

  /// Rodzaj z numerów dyscypliny w pliku .fit; nieznane dają [other].
  factory Activity.fromCodes(int? sport, int? subSport) =>
      switch ((sport, subSport)) {
        (_, 1 || 45) => treadmill,
        (_, 14) => rowing,
        (_, 15) => elliptical,
        (_, 16) => stairs,
        (_, 20) => strength,
        (_, 5 || 6) => indoorCycling,
        (1, _) => running,
        (2 || 21, _) => cycling,
        (5, _) => swimming,
        (11, _) => walking,
        (16 || 17, _) => hiking,
        (13, _) => skiing,
        (15, _) => rowing,
        _ => other,
      };

  String get label => switch (this) {
    running => tr('Bieg', 'Run'),
    treadmill => tr('Bieżnia', 'Treadmill'),
    walking => tr('Marsz', 'Walk'),
    hiking => tr('Wędrówka', 'Hike'),
    cycling => tr('Rower', 'Cycling'),
    indoorCycling => tr('Rower stacjonarny', 'Indoor cycling'),
    rowing => tr('Wioślarz', 'Rowing'),
    stairs => tr('Schody', 'Stairs'),
    elliptical => tr('Orbitrek', 'Elliptical'),
    swimming => tr('Pływanie', 'Swimming'),
    skiing => tr('Narty', 'Skiing'),
    strength => tr('Trening siłowy', 'Strength training'),
    other => tr('Trening', 'Workout'),
  };

  SpeedUnit get speedUnit => switch (this) {
    running || treadmill || walking => SpeedUnit.perKilometer,
    rowing => SpeedUnit.perHalfKilometer,
    swimming => SpeedUnit.perHundredMeters,
    _ => SpeedUnit.kilometersPerHour,
  };

  /// Czy kadencja to kroki. Zegarek liczy wtedy kroki jednej nogi, a trenerzy
  /// i maszyny obu.
  bool get hasSteps => switch (this) {
    running || treadmill || walking || hiking || stairs => true,
    _ => false,
  };

  /// Czy sama kadencja mówi, jak ciężko się pracuje. Na schodach krok ma
  /// zawsze tę samą wysokość, a na rowerze decyduje jeszcze opór.
  bool get isPacedByCadence => this == stairs;

  /// Czy o tempie i tętnie decyduje przede wszystkim teren. Sama prędkość nic
  /// wtedy nie mówi o wydajności.
  bool get isLedByTerrain => this == hiking || this == skiing;

  /// Czy z samej prędkości widać, jak ciężko się pracuje. Na rowerze
  /// w terenie zależy ona też od podjazdów, wiatru i świateł.
  bool get isPacedByEffort => switch (this) {
    hiking || skiing || cycling || other => false,
    _ => true,
  };

  /// Czy tempo, moc i kroki znaczą w obu dyscyplinach to samo, np. w biegu
  /// i na bieżni.
  bool isLike(Activity other) =>
      this == other ||
      const [
        {running, treadmill, walking, hiking},
        {cycling, indoorCycling},
      ].any((kinds) => kinds.contains(this) && kinds.contains(other));

  /// Czy wysokość z zegarka coś mówi; na bieżni to tylko wahania ciśnienia.
  bool get hasTerrain => switch (this) {
    running || walking || hiking || cycling || skiing || other => true,
    _ => false,
  };
}

/// Jak zapisać prędkość: w biegu jako tempo, a na rowerze w km/h.
enum SpeedUnit {
  perKilometer(1000, '/km'),
  perHalfKilometer(500, '/500 m'),
  perHundredMeters(100, '/100 m'),
  kilometersPerHour(0, 'km/h');

  const SpeedUnit(this.meters, this.suffix);

  /// Dystans, na który podaje się czas; 0, gdy podaje się prędkość.
  final int meters;
  final String suffix;

  bool get isPace => meters > 0;

  String get label => isPace ? tr('Tempo', 'Pace') : tr('Prędkość', 'Speed');

  /// Sama liczba, np. „5:12” albo „32,4”. Bez ruchu nie ma tempa.
  String plain(double metersPerSecond) {
    if (!isPace) {
      return formatDecimals(metersPerSecond * 3.6, 1);
    }
    if (metersPerSecond < 0.3) return '–';
    return formatSplit((meters / metersPerSecond).roundToDouble());
  }

  /// Liczba z jednostką, np. „5:12/km” albo „32,4 km/h”.
  String format(double metersPerSecond) {
    final value = plain(metersPerSecond);
    if (value == '–') return value;
    return isPace ? '$value$suffix' : '$value $suffix';
  }

  /// Prędkość z zapisu użytkownika albo z podziałki; odwrotność [plain].
  double metersPerSecond(double value) => isPace ? meters / value : value / 3.6;
}
