import 'dart:math' as math;

import 'completed_workout.dart';
import 'endurance_equipment.dart';
import 'endurance_protocol.dart';
import 'endurance_result.dart';
import 'exercise.dart';
import 'heart_rate_analysis.dart';
import 'heart_rate_track.dart';
import 'heart_rate_zones.dart';
import 'stair_machine.dart';
import 'training_week.dart';

/// Przewyższenie w metrach; [isEstimated], gdy wynika tylko z poziomu
/// maszyny, a nie z liczby kroków.
typedef Climb = ({double meters, bool isEstimated});

/// Jeden protokół z historii: co było w planie i co z tego wyszło.
class EnduranceEntry {
  const EnduranceEntry({
    required this.date,
    required this.exercise,
    required this.result,
    this.isReduced = false,
    this.heartRate,
  });

  /// Protokoły zapisane w [workout] jako [log].
  static List<EnduranceEntry> from(CompletedWorkout workout, ExerciseLog log) =>
      [
        if (log.exercise case final EnduranceExercise exercise)
          for (final result in log.results)
            if (result is EnduranceResult)
              EnduranceEntry(
                date: workout.startedAt,
                exercise: exercise,
                result: result,
                isReduced: workout.isReduced,
                heartRate: workout.heartRate,
              ),
      ];

  final DateTime date;
  final EnduranceExercise exercise;
  final EnduranceResult result;

  /// Wpis z lżejszego tygodnia, deloadu albo taperu.
  final bool isReduced;

  /// Tętno dołączone do treningu; `null`, gdy go nie ma.
  final HeartRateTrack? heartRate;

  /// Obciążenie sesji: RPE razy minuty całego protokołu; `null` bez RPE.
  double? get effortLoad => switch (result.effort) {
    final effort? => effort * result.time.inSeconds / 60,
    null => null,
  };

  Iterable<({ProtocolStep step, Duration duration})> get _laps sync* {
    final steps = exercise.protocol.steps;
    for (final lap in result.laps) {
      if (lap.step < steps.length) {
        yield (step: steps[lap.step], duration: lap.duration);
      }
    }
  }

  Duration _sum(bool Function(ProtocolStep step) counts) => _laps
      .where((lap) => counts(lap.step))
      .fold(Duration.zero, (sum, lap) => sum + lap.duration);

  /// Czas w intensywności docelowej i strefach od Z3 wzwyż.
  Duration get hardTime => _sum((step) => step.isHard);

  /// Czas w Z1–Z2, razem z przerwami, rozgrzewką i rozchodzeniem.
  Duration get easyTime => _sum((step) => !step.isHard);

  /// Czas odcinków wysiłku z części głównej.
  Duration get workTime => _sum((step) => step.role == StepRole.work);

  /// Dystans odcinków wysiłku; `null`, gdy sprzęt go nie daje, np. rower
  /// pokazujący samą moc.
  ///
  /// Prędkość jest jedna dla całego protokołu i dotyczy wysiłku, więc
  /// przerw i rozgrzewki się nie dolicza.
  double? get meters {
    var sum = 0.0;
    for (final (:step, :duration) in _laps) {
      if (step.role != StepRole.work) continue;
      if (step.length.meters case final meters?) {
        sum += meters;
      } else if (_metersPerSecond case final speed?) {
        sum += speed * duration.inSeconds;
      } else {
        return null;
      }
    }
    return sum == 0 ? null : sum;
  }

  double? get _metersPerSecond => switch ((result.metric, result.output)) {
    (EnduranceMetric.speed, final kilometersPerHour?) =>
      kilometersPerHour / 3.6,
    (EnduranceMetric.split, final seconds?) => 500 / seconds,
    _ => null,
  };

  /// Nachylenie bieżni w procentach: wpisane po treningu albo z planu.
  double? get incline => result.incline ?? exercise.incline;

  /// Przewyższenie odcinków wysiłku: z nachylenia bieżni albo ze schodów
  /// zapisanych z wynikiem, a bez nich z [fallback]; `null`, gdy nie da się
  /// go policzyć.
  Climb? climb({StairMachine? fallback}) {
    if (exercise.equipment != EnduranceEquipment.stairs) {
      final meters = this.meters;
      final incline = this.incline ?? 0;
      if (meters == null || incline == 0) return null;
      // Bieżnia mierzy drogę wzdłuż pasa, a nie w poziomie.
      return (
        meters: meters * math.sin(math.atan(incline / 100)),
        isEstimated: false,
      );
    }
    final machine = result.machine ?? fallback;
    if (machine == null) return null;
    final minutes = workTime.inSeconds / 60;
    if (result.stepsPerMinute case final steps?) {
      return (
        meters: machine.climb(
          stepsPerMinute: steps.toDouble(),
          minutes: minutes,
        ),
        isEstimated: false,
      );
    }
    final level = result.metric == EnduranceMetric.level ? result.output : null;
    final steps = level == null ? null : machine.stepsPerMinuteAt(level);
    return steps == null
        ? null
        : (
            meters: machine.climb(stepsPerMinute: steps, minutes: minutes),
            isEstimated: true,
          );
  }
}

/// Protokoły o tej samej nazwie na tym samym sprzęcie, od najnowszego. Tylko
/// one mają porównywalną prędkość, moc albo poziom.
class EnduranceSeries {
  EnduranceSeries._(this.entries);

  final List<EnduranceEntry> entries;

  EnduranceEntry get latest => entries.first;
  String get name => latest.exercise.name;
  String get equipmentLabel =>
      latest.exercise.equipment == EnduranceEquipment.other
      ? latest.exercise.equipmentLabel
      : latest.exercise.equipment.label;
  EnduranceMetric? get metric => latest.exercise.equipment.metric;

  /// Wpisy z wartością ze sprzętu, od najstarszego, na wykres.
  List<EnduranceEntry> get measured => [
    for (final entry in entries.reversed)
      if (entry.result.output != null && entry.result.metric == metric) entry,
  ];
}

/// Ruch na jednym sprzęcie w ciągu tygodnia.
typedef EquipmentWeek = ({
  EnduranceEquipment equipment,
  Duration time,
  double? meters,
  Climb? climb,
});

/// Trening wytrzymałościowy w jednym tygodniu.
class EnduranceWeek {
  EnduranceWeek(this.week, List<EnduranceEntry> entries)
    : entries = List.unmodifiable(entries);

  final TrainingWeek week;
  final List<EnduranceEntry> entries;

  Duration _sum(Duration Function(EnduranceEntry entry) of) =>
      entries.fold(Duration.zero, (sum, entry) => sum + of(entry));

  Duration get hardTime => _sum((entry) => entry.hardTime);
  Duration get easyTime => _sum((entry) => entry.easyTime);

  /// Suma RPE × minuty; `null`, gdy przy żadnym treningu nie podano RPE.
  double? get effortLoad =>
      _total([for (final entry in entries) entry.effortLoad]);

  /// Suma TRIMP z treningów z tętnem; `null`, gdy nie ma żadnego.
  double? trimpIn(HeartRateZones zones) => _total([
    for (final entry in entries)
      HeartRateAnalysis.of(entry, zones: zones)?.trimp,
  ]);

  /// Dystans i przewyższenie na kolejnych sprzętach; [fallback] to schody
  /// dla wyników, które nie mają zapisanej maszyny.
  List<EquipmentWeek> byEquipment({StairMachine? fallback}) => [
    for (final equipment in EnduranceEquipment.values)
      if ([
            for (final entry in entries)
              if (entry.exercise.equipment == equipment) entry,
          ]
          case final used when used.isNotEmpty)
        (
          equipment: equipment,
          time: used.fold(
            Duration.zero,
            (sum, entry) => sum + entry.result.time,
          ),
          meters: _total([for (final entry in used) entry.meters]),
          climb: _totalClimb([
            for (final entry in used) entry.climb(fallback: fallback),
          ]),
        ),
  ];

  static double? _total(List<double?> values) {
    final known = values.nonNulls;
    return known.isEmpty
        ? null
        : known.fold<double>(0, (sum, value) => sum + value);
  }

  static Climb? _totalClimb(List<Climb?> climbs) {
    final known = climbs.nonNulls.toList();
    if (known.isEmpty) return null;
    return (
      meters: known.fold(0, (sum, climb) => sum + climb.meters),
      isEstimated: known.any((climb) => climb.isEstimated),
    );
  }
}

/// Cały trening wytrzymałościowy z historii.
class EnduranceHistory {
  EnduranceHistory(Iterable<CompletedWorkout> workouts)
    : entries = List.unmodifiable(
        <EnduranceEntry>[
          for (final workout in workouts)
            for (final log in workout.logs)
              ...EnduranceEntry.from(workout, log),
        ]..sort((a, b) => b.date.compareTo(a.date)),
      );

  /// Od najnowszego.
  final List<EnduranceEntry> entries;

  bool get isEmpty => entries.isEmpty;

  /// Ostatni zwykły wynik ćwiczenia [exercise] na tym samym sprzęcie,
  /// a gdy takiego nie ma, ostatni z lżejszego tygodnia.
  EnduranceEntry? previousFor(EnduranceExercise exercise) {
    final key = _keyOf(exercise);
    final same = entries.where((entry) => _keyOf(entry.exercise) == key);
    return same.where((entry) => !entry.isReduced).firstOrNull ??
        same.firstOrNull;
  }

  /// Treningi, z którymi da się porównać tętno z [entry]: to samo ćwiczenie
  /// na tym samym sprzęcie, też z dołączonym plikiem. Od najnowszego.
  List<EnduranceEntry> comparableTo(EnduranceEntry entry) {
    final key = _keyOf(entry.exercise);
    return [
      for (final other in entries)
        if (!identical(other.result, entry.result) &&
            _keyOf(other.exercise) == key &&
            HeartRateAnalysis.of(other) != null)
          other,
    ];
  }

  /// Trening, z którym najlepiej porównać [entry]: ostatni wcześniejszy
  /// z takimi samymi odcinkami, bo tylko wtedy różnice mówią o formie. Potem
  /// ostatni zwykły, a na końcu ostatni z lżejszego tygodnia.
  EnduranceEntry? bestComparisonFor(EnduranceEntry entry) {
    final earlier = comparableTo(entry)
        .where((other) => other.date.isBefore(entry.date))
        .toList();
    return earlier
            .where(
              (other) => other.exercise.protocol == entry.exercise.protocol,
            )
            .firstOrNull ??
        earlier.where((other) => !other.isReduced).firstOrNull ??
        earlier.firstOrNull;
  }

  /// Protokoły pogrupowane po nazwie i sprzęcie, od ostatnio robionych.
  List<EnduranceSeries> get series {
    final byKey = <String, List<EnduranceEntry>>{};
    for (final entry in entries) {
      (byKey[_keyOf(entry.exercise)] ??= []).add(entry);
    }
    return [
      for (final entries in byKey.values)
        EnduranceSeries._(List.unmodifiable(entries)),
    ];
  }

  /// Seria z wynikiem ćwiczenia [exercise]; `null`, gdy go nie było.
  EnduranceSeries? seriesOf(EnduranceExercise exercise) {
    final key = _keyOf(exercise);
    return series
        .where((series) => _keyOf(series.latest.exercise) == key)
        .firstOrNull;
  }

  static String _keyOf(EnduranceExercise exercise) => [
    exerciseKey(exercise.name),
    exercise.equipment.name,
    exerciseKey(exercise.equipmentName),
  ].join('\n');

  /// Ostatnie tygodnie do [now], od najstarszego, także te bez treningu.
  /// Najwyżej [count] i nie wcześniej niż pierwszy trening.
  List<EnduranceWeek> weeksUntil(DateTime now, {int count = 12}) {
    if (isEmpty) return const [];
    final first = TrainingWeek.of(entries.last.date);
    final weeks = <EnduranceWeek>[];
    for (
      var week = TrainingWeek.of(now);
      !week.isBefore(first) && weeks.length < count;
      week = week.previous
    ) {
      weeks.add(
        EnduranceWeek(week, [
          for (final entry in entries)
            if (week.contains(entry.date)) entry,
        ]),
      );
    }
    return weeks.reversed.toList();
  }
}
