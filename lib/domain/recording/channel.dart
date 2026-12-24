import '../formatting.dart';
import '../heart_rate_track.dart';
import '../language.dart';
import 'activity.dart';

/// Co zegarek zapisuje w kolejnych sekundach.
enum Channel {
  /// Uderzenia na minutę, z pasa albo z nadgarstka.
  heartRate(25, 250),

  /// Uderzenia na minutę z samego nadgarstka, gdy obok działał pas.
  wristHeartRate(25, 250),

  /// Metry na sekundę.
  speed(0, 45),

  /// Waty.
  power(0, 3000),

  /// Kroki obu nóg, obroty albo pociągnięcia na minutę.
  cadence(0, 300),

  /// Metry nad poziomem morza.
  altitude(-500, 9000),

  /// Milisekundy, przez które stopa dotyka podłoża.
  contactTime(80, 600),

  /// Centymetry, o które ciało unosi się przy każdym kroku.
  oscillation(1, 25),

  /// Metry.
  stepLength(0.2, 3),

  /// Oddechy na minutę, z pasa na klatce.
  breathing(4, 90),

  /// Metry od początku zapisu.
  distance(0, 2000000),

  /// Stopnie.
  latitude(-90, 90),
  longitude(-180, 180);

  const Channel(this._lowest, this._highest);

  final double _lowest;
  final double _highest;

  /// Kanały z własnym wykresem, w kolejności na ekranie.
  static const charted = [
    heartRate,
    speed,
    power,
    cadence,
    altitude,
    breathing,
    contactTime,
    oscillation,
    stepLength,
  ];

  /// Technika biegu z czujnika w pasie albo z zegarka.
  static const technique = [cadence, contactTime, oscillation, stepLength];

  /// Czy to nie jest pomyłka czujnika.
  bool isPlausible(double value) => value >= _lowest && value <= _highest;

  /// Czy zero znaczy „nic się nie dzieje”, a nie wynik. Sam ciąg zer to kanał,
  /// którego zegarek nie mierzył.
  bool get canBeIdle => switch (this) {
    speed || power || cadence || distance => true,
    _ => false,
  };

  /// Czy wartość spada do zera od razu, a nie stopniowo. Między krokami
  /// a postojem nie ma kroków w połowie tempa.
  bool get _stopsAtOnce => this == power || this == cadence;

  /// Wartość w krótkiej przerwie między pomiarami [from] i [to], w części
  /// [share] drogi. Tętno zostaje liczbą całkowitą, jak w zegarku, żeby
  /// każda średnia z tego samego zapisu wychodziła tak samo.
  double between(double from, double to, double share) => switch (this) {
    heartRate ||
    wristHeartRate => HeartRateTrack.filledBetween(from, to, share).toDouble(),
    _ when _stopsAtOnce && (from == 0 || to == 0) => from,
    _ => from + (to - from) * share,
  };

  /// Czy postój nie liczy się do średniej. Kadencja mówi o ruchu, więc zera
  /// na światłach tylko by ją zaniżały.
  bool get skipsIdle => this == cadence;

  String labelIn(Activity activity) => switch (this) {
    heartRate => tr('Tętno', 'Heart rate'),
    wristHeartRate => tr('Tętno z nadgarstka', 'Wrist heart rate'),
    speed => activity.speedUnit.label,
    power => tr('Moc', 'Power'),
    cadence => tr('Kadencja', 'Cadence'),
    altitude => tr('Wysokość', 'Altitude'),
    contactTime => tr('Kontakt z podłożem', 'Ground contact time'),
    oscillation => tr('Oscylacja pionowa', 'Vertical oscillation'),
    stepLength => tr('Długość kroku', 'Step length'),
    breathing => tr('Oddechy', 'Breathing rate'),
    distance => tr('Dystans', 'Distance'),
    latitude => tr('Szerokość geograficzna', 'Latitude'),
    longitude => tr('Długość geograficzna', 'Longitude'),
  };

  String unitIn(Activity activity) => switch (this) {
    heartRate || wristHeartRate => tr('ud./min', 'bpm'),
    speed => activity.speedUnit.suffix,
    power => 'W',
    cadence when activity.hasSteps => tr('kroków/min', 'spm'),
    cadence when activity == Activity.rowing => tr('pociągnięć/min', 'spm'),
    cadence => tr('obr./min', 'rpm'),
    altitude || stepLength || distance => 'm',
    contactTime => 'ms',
    oscillation => 'cm',
    breathing => tr('odd./min', 'br/min'),
    latitude || longitude => '°',
  };

  /// Jednostka jako nagłówek kolumny z samymi liczbami, np. „min/km”.
  String headerIn(Activity activity) => switch (this) {
    speed when activity.speedUnit.isPace => 'min${activity.speedUnit.suffix}',
    cadence when activity.hasSteps => tr('kroki/min', 'steps/min'),
    cadence when activity == Activity.rowing => tr('poc./min', 'spm'),
    _ => unitIn(activity),
  };

  /// Sama liczba z taką dokładnością, jaka ma sens dla tego kanału.
  String plain(double value, Activity activity) => switch (this) {
    speed => activity.speedUnit.plain(value),
    oscillation => formatDecimals(value, 1),
    stepLength => formatDecimals(value, 2),
    _ => '${value.round()}',
  };

  /// [value] z dokładnością z [plain]. Różnica takich liczb zgadza się
  /// z tym, co widać: 35 i 41 zawsze daje 6. Tempo zaokrągla się osobno, bo
  /// jest odwrotnością prędkości.
  double shown(double value) {
    final parts = switch (this) {
      // Dziesiąte części kilometra na godzinę.
      speed => 36,
      oscillation => 10,
      stepLength => 100,
      _ => 1,
    };
    return (value * parts).roundToDouble() / parts;
  }

  /// Liczba z jednostką, np. „165 ud./min” albo „5:12/km”.
  String format(double value, Activity activity) => this == speed
      ? activity.speedUnit.format(value)
      : '${plain(value, activity)} ${unitIn(activity)}';
}
