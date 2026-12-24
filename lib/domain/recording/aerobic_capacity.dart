import 'dart:math' as math;

import '../heart_rate_zones.dart';
import '../time_range.dart';
import 'activity.dart';
import 'channel.dart';
import 'recording.dart';
import 'workout_split.dart';

/// Jeden wysiłek na schodach: metry w górę na minutę i tętno, gdy serce już
/// go dogoniło.
typedef ClimbingEffort = ({double climb, double beats});

/// Pułap tlenowy (VO2max) oszacowany z wysiłku na schodach.
///
/// Zegarek liczy go z biegu i z roweru, a ze schodów nie, choć właśnie na
/// nich najlepiej wiadomo, ile tlenu kosztuje praca: każdy metr w górę tyle
/// samo na kilogram ciała. Skoro znany jest koszt i to, jaką część zakresu
/// tętna zajął, da się policzyć, ile byłoby przy tętnie maksymalnym.
///
/// Wzory i ich dokładność opisuje `docs/analiza-fit.md`.
class AerobicCapacity {
  AerobicCapacity._(this.efforts, this._max);

  /// `null` poza schodami, bez tętna maksymalnego i gdy żaden wysiłek nie był
  /// dość długi i mocny.
  ///
  /// [stepMeters] to wysokość stopnia.
  static AerobicCapacity? of(
    Recording recording,
    WorkoutSplit split, {
    required HeartRateZones? zones,
    required double stepMeters,
  }) {
    if (zones == null || recording.activity != Activity.stairs) return null;
    final efforts = [
      for (final range in split.work.isEmpty ? [recording.whole] : split.work)
        if (range.length >= _shortest)
          if (_effortIn(recording, range, stepMeters) case final effort?
              when effort.beats >= zones.max * _leastShare)
            effort,
    ];
    return efforts.isEmpty ? null : AerobicCapacity._(efforts, zones.max);
  }

  static ClimbingEffort? _effortIn(
    Recording recording,
    TimeRange range,
    double stepMeters,
  ) {
    // W długim wysiłku tętno rośnie dalej, choć tlenu nie potrzeba więcej.
    final end = range.length > _longest ? range.from + _longest : range.to;
    final steps = recording.average(Channel.cadence, (
      from: range.from,
      to: end,
    ));
    final beats = recording.average(Channel.heartRate, (
      from: end - const Duration(minutes: 1),
      to: end,
    ));
    return steps == null || beats == null
        ? null
        : (climb: steps * stepMeters, beats: beats);
  }

  /// Wysiłki, z których jest wynik.
  final List<ClimbingEffort> efforts;

  final int _max;

  /// Krótszy interwał kończy się, zanim zużycie tlenu się ustali.
  static const _shortest = Duration(minutes: 3);
  static const _longest = Duration(minutes: 10);

  /// Od tej części tętna maksymalnego wynik mało zależy od spoczynkowego,
  /// którego plik nie podaje.
  static const _leastShare = 0.8;

  /// Zużycie tlenu bez ruchu i na każdy metr w górę, w ml na kilogram.
  static const _resting = 3.5;
  static const _perMeter = 2.0;

  /// O taką część wynik potrafi się różnić od badania w laboratorium.
  static const error = 0.2;

  /// Szacunek w ml tlenu na kilogram masy ciała na minutę.
  late final double estimate = _averageOf((effort) => from(effort, max: _max));

  /// Szacunek z jednego wysiłku przy tętnie maksymalnym [max].
  static double from(ClimbingEffort effort, {required int max}) {
    // Część zakresu od tętna spoczynkowego do maksymalnego. Tyle samo wynosi
    // udział w zakresie zużycia tlenu.
    final share =
        (effort.beats - HeartRateZones.usualResting) /
        (max - HeartRateZones.usualResting);
    return share <= 0
        ? double.infinity
        : _resting + effort.climb * _perMeter / math.min(1, share);
  }

  double get low => estimate * (1 - error);
  double get high => estimate * (1 + error);

  /// Średnio metrów w górę na minutę.
  double get climb => _averageOf((effort) => effort.climb);

  /// Średnie tętno pod koniec wysiłków jako część maksymalnego.
  double get beatsShare => _averageOf((effort) => effort.beats) / _max;

  double _averageOf(double Function(ClimbingEffort effort) valueOf) =>
      efforts.fold(0.0, (sum, effort) => sum + valueOf(effort)) /
      efforts.length;
}
