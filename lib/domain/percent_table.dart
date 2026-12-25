import 'dart:math' as math;

import 'int_range.dart';
import 'progress.dart';

/// Jaką częścią 1RM jest ciężar na [reps] powtórzeń z zapasem [reserve], np.
/// 0,81 dla 5 powt. z RIR 2. Ten sam wzór co w kalkulatorze 1RM.
double shareForReps(int reps, {int reserve = 0}) =>
    weightForReps(1, reps + reserve);

/// Wiersz tabeli % 1RM: ile powtórzeń do upadku robi się z danym ciężarem.
class PercentRow {
  const PercentRow(this.percent, {this.average});

  final int percent;

  /// Średnia liczba powtórzeń do upadku z metaregresji 952 testów (Nuzzo i in.
  /// 2024); `null` przy 100%, bo to z definicji jedno.
  final int? average;

  /// Wiersze od 100 do 50%.
  static const all = [
    PercentRow(100),
    PercentRow(95, average: 3),
    PercentRow(90, average: 5),
    PercentRow(85, average: 7),
    PercentRow(80, average: 10),
    PercentRow(75, average: 12),
    PercentRow(70, average: 15),
    PercentRow(65, average: 17),
    PercentRow(60, average: 20),
    PercentRow(55, average: 22),
    PercentRow(50, average: 26),
  ];

  double get share => percent / 100;

  /// Powtórzenia ze wzoru Epleya, odwrotnie niż [weightForReps].
  int get formulaReps => math.max(1, (30 * (1 / share - 1)).round());

  /// Odchylenie standardowe między ludźmi. W tej samej pracy wynosi 2,51
  /// powt. przy 80% i 4,36 przy 60%, a między nimi rośnie wykładniczo.
  double get _spread =>
      2.51 * math.pow(4.36 / 2.51, (80 - percent) / 20).toDouble();

  /// Powtórzenia, które robi mniej więcej dwie trzecie ludzi: średnia
  /// i odchylenie w obie strony.
  IntRange? get observed => switch (average) {
    final average? => IntRange(
      (average - _spread).round(),
      (average + _spread).round(),
    ),
    null => null,
  };
}
