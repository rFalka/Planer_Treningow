import 'dart:math' as math;

import '../trend.dart';
import 'channel.dart';
import 'heart_rate_overlay.dart';
import 'recording.dart';
import 'recording_analysis.dart';
import 'recording_setup.dart';

/// Co można śledzić w kolejnych treningach tego samego typu.
enum SeriesMetric {
  /// Tętno przeliczone na typową pracę z całej serii.
  sameWorkBeats,

  /// Szacowany VO2max, z tych samych danych co [sameWorkBeats].
  capacity,

  /// Tempo, moc albo kroki w wysiłku.
  work,

  /// Tętno pod koniec interwałów, a w ciągłym wysiłku średnie.
  effortBeats,

  /// Tętno z ostatniej minuty rozgrzewki.
  warmUpBeats,

  /// Spadek tętna po krótkiej przerwie, zwykle po 60 s, i po 2 min.
  drop,
  longDrop,

  /// Minuty od 90% tętna maksymalnego w samych interwałach.
  nearMax,

  /// Zmiana wydajności w trakcie treningu, w procentach.
  change,

  /// Obciążenie całego treningu.
  trimp;

  /// Zwykły błąd jednego pomiaru, gdy forma się nie zmienia. [value] to
  /// wartość z treningu, a [count] liczba interwałów, z których jest średnia.
  ///
  /// Skąd są te liczby, opisuje `docs/analiza-fit.md`.
  double noiseOf(double value, {required int count}) => switch (this) {
    sameWorkBeats || effortBeats || warmUpBeats => 3,
    // Trzy uderzenia to ok. 2% zakresu od spoczynkowego do tętna wysiłku.
    capacity => value * 0.02,
    work => value.abs() * 0.01,
    drop || longDrop => value.abs() * 0.25 / math.sqrt(math.max(1, count)),
    nearMax => 1,
    change => 2,
    trimp => value.abs() * 0.05,
  };
}

/// Dlaczego trening nie pasuje do serii.
enum OmissionReason {
  noDate,
  otherActivity,

  /// Inna liczba albo długość interwałów niż w otwartym treningu.
  otherIntervals,

  /// Praca tak różna, że to inny trening, np. marsz zamiast biegu.
  otherWork,
}

typedef OmittedWorkout = ({Recording recording, OmissionReason reason});

/// Wartość wskaźnika w jednym treningu.
typedef SeriesPoint = ({RecordingAnalysis workout, double value});

/// Kilka treningów tego samego typu po kolei, np. norweskie 4 × 4 z dwóch
/// miesięcy.
///
/// Dwa treningi różnią się choćby dlatego, że jeden był po gorszej nocy.
/// Dopiero z kilku widać, co jest zmianą formy, a co zwykłym wahaniem.
class WorkoutSeries {
  /// Układa [workouts] od najstarszego. Pomija te bez daty, bo nie wiadomo,
  /// gdzie je wstawić, i drugi raz ten sam plik.
  factory WorkoutSeries(
    Iterable<RecordingAnalysis> workouts, {
    Iterable<OmittedWorkout> omitted = const [],
  }) {
    final starts = <DateTime>{};
    return WorkoutSeries._(
      [
        for (final workout in workouts)
          if (workout.recording.hasDate && starts.add(workout.recording.start))
            workout,
      ]..sort((a, b) => a.recording.start.compareTo(b.recording.start)),
      omitted,
    );
  }

  /// Trening [base] i te z [others], które da się podzielić tak samo jak on.
  /// Reszta trafia do [omitted].
  ///
  /// Wszystkie dzieli ten sam schemat albo to samo szukanie interwałów, a
  /// liczy [analyze], więc różnice między nimi nie wynikają z ustawień.
  /// Długie zapisy liczą się po pół sekundy, więc przed każdym czeka na
  /// [pause], żeby ekran mógł się odświeżyć.
  static Future<WorkoutSeries> like(
    RecordingSetup base,
    Iterable<Recording> others, {
    required RecordingAnalysis Function(RecordingSetup setup) analyze,
    Future<void> Function()? pause,
  }) async {
    final workouts = <RecordingAnalysis>[];
    final omitted = <OmittedWorkout>[];
    final opened = analyze(base);
    void add(RecordingSetup setup) {
      final workout = setup == base ? opened : analyze(setup);
      final reason = _reasonAgainst(setup, workout, base, opened);
      reason == null
          ? workouts.add(workout)
          : omitted.add((recording: setup.recording, reason: reason));
    }

    add(base);
    for (final other in others) {
      await pause?.call();
      add(base.appliedTo(other));
    }
    return WorkoutSeries(workouts, omitted: omitted);
  }

  static OmissionReason? _reasonAgainst(
    RecordingSetup setup,
    RecordingAnalysis workout,
    RecordingSetup base,
    RecordingAnalysis opened,
  ) {
    final recording = workout.recording;
    if (!recording.hasDate) return OmissionReason.noDate;
    if (!recording.activity.isLike(opened.recording.activity)) {
      return OmissionReason.otherActivity;
    }
    if (!setup.isSplitLike(base)) return OmissionReason.otherIntervals;
    final (own, other) = (workout.efficiency, opened.efficiency);
    if (own == null || other == null || own.channel != other.channel) {
      return null;
    }
    return (own.output / other.output - 1).abs() > _mostDifferentWork
        ? OmissionReason.otherWork
        : null;
  }

  /// O taką część może się różnić praca w jednej serii.
  static const _mostDifferentWork = 0.5;

  WorkoutSeries._(
    List<RecordingAnalysis> workouts,
    Iterable<OmittedWorkout> omitted,
  ) : workouts = List.unmodifiable(workouts),
      omitted = List.unmodifiable(omitted);

  final List<RecordingAnalysis> workouts;

  /// Treningi, których nie da się uczciwie porównać z resztą.
  final List<OmittedWorkout> omitted;

  /// Z dwóch treningów wychodzi porównanie, a nie kierunek zmian.
  static const least = 3;

  bool get isEnough => workouts.length >= least;

  /// Tętno wszystkich treningów na jednej osi, na kilka sposobów.
  late final List<HeartRateOverlay> overlays = HeartRateOverlay.of(workouts);

  /// Co mówi o pracy we wszystkich treningach; `null`, gdy nie ma czego
  /// zestawić, np. gdy tylko część ma pomiar mocy.
  late final Channel? channel = () {
    final channels = {
      for (final workout in workouts) workout.efficiency?.channel,
    };
    return channels.length == 1 ? channels.single : null;
  }();

  /// Środkowa praca z całej serii.
  late final double _usualWork = () {
    final outputs = [for (final workout in workouts) workout.efficiency!.output]
      ..sort();
    final middle = outputs.length ~/ 2;
    return outputs.length.isOdd
        ? outputs[middle]
        : (outputs[middle - 1] + outputs[middle]) / 2;
  }();

  /// `null`, gdy w tym treningu nie da się tego policzyć tak jak w reszcie.
  double? valueOf(SeriesMetric metric, RecordingAnalysis workout) {
    final heart = workout.heartRate;
    final first = workouts.first.heartRate;
    final efficiency = channel == null ? null : workout.efficiency;
    return switch (metric) {
      SeriesMetric.sameWorkBeats =>
        efficiency == null ? null : workout.beatsAt(_usualWork),
      SeriesMetric.capacity => workout.capacity?.estimate,
      SeriesMetric.work => efficiency?.output,
      SeriesMetric.effortBeats => workout.effortBeats,
      SeriesMetric.warmUpBeats => switch (workout.warmUpEnd) {
        final range? => workout.recording.average(Channel.heartRate, range),
        null => null,
      },
      SeriesMetric.drop =>
        heart?.dropTime == first?.dropTime ? heart?.averageDrop : null,
      SeriesMetric.longDrop => heart?.averageLongDrop,
      SeriesMetric.nearMax =>
        workout.split.hasIntervals
            ? switch (heart?.workNearMax) {
                final time? => time.inSeconds / 60,
                null => null,
              }
            : null,
      SeriesMetric.change => efficiency?.change?.percent,
      SeriesMetric.trimp => heart?.trimp,
    };
  }

  /// Treningi, w których da się policzyć [metric], od najstarszego.
  List<SeriesPoint> pointsOf(SeriesMetric metric) => [
    for (final workout in workouts)
      if (valueOf(metric, workout) case final value?)
        (workout: workout, value: value),
  ];

  /// Wskaźniki, które da się policzyć w co najmniej trzech treningach, a gdy
  /// jest ich mniej, we wszystkich.
  late final List<SeriesMetric> metrics = [
    for (final metric in SeriesMetric.values)
      if (pointsOf(metric).length >= math.min(least, workouts.length)) metric,
  ];

  /// Czy praca rosła, a tętno było już blisko maksymalnego. Serce za nią
  /// wtedy nie nadąża, więc tętno przy tej samej pracy maleje, a szacowany
  /// VO2max rośnie, także od samego mocniejszego wysiłku.
  late final bool isNearLimit = () {
    final max = workouts.last.zones?.max;
    final (work, beats) = (
      trendOf(SeriesMetric.work),
      trendOf(SeriesMetric.effortBeats),
    );
    return max != null &&
        work != null &&
        work.isClear &&
        work.change > 0 &&
        beats != null &&
        beats.to >= max * 0.95;
  }();

  /// Jak [metric] zmieniał się w czasie; `null`, gdy treningów jest za mało.
  SeriesTrend? trendOf(SeriesMetric metric) {
    final points = pointsOf(metric);
    if (points.length < least) return null;
    final average =
        points.fold(0.0, (sum, point) => sum + point.value) / points.length;
    return SeriesTrend._(
      points,
      noise: metric.noiseOf(average, count: workouts.first.split.work.length),
    );
  }
}

/// Kierunek zmian jednego wskaźnika w serii.
class SeriesTrend {
  SeriesTrend._(this.points, {required this._noise});

  /// Treningi od najstarszego, każdy z innego czasu.
  final List<SeriesPoint> points;
  final double _noise;

  late final Trend _trend = Trend.through([
    for (final (:workout, :value) in points) (x: _daysTo(workout), y: value),
  ])!;

  double _daysTo(RecordingAnalysis workout) =>
      workout.recording.start
          .difference(points.first.workout.recording.start)
          .inSeconds /
      (24 * 60 * 60);

  /// Wartości na początku i na końcu. Pochodzą z prostej dopasowanej do
  /// wszystkich treningów, więc jeden słabszy dzień ich nie zmienia.
  double get from => levelAt(points.first.workout);
  double get to => levelAt(points.last.workout);

  double get change => to - from;

  double levelAt(RecordingAnalysis workout) => _trend.at(_daysTo(workout));

  /// O tyle pojedynczy trening różni się zwykle od kierunku zmian.
  double get usual => _trend.usual(noise: _noise);

  /// Mniejsza zmiana mogła wyjść przypadkiem.
  double get margin => _trend.margin(noise: _noise);

  bool get isClear => change.abs() > margin;
}
