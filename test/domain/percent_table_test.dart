import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/percent_table.dart';
import 'package:planer_treningow/domain/progress.dart';

void main() {
  test('powtórzenia z zapasem to ten sam wzór co w kalkulatorze 1RM', () {
    expect((shareForReps(5, reserve: 2) * 100).round(), 81);
    expect(shareForReps(1), 1);
    expect(shareForReps(8), shareForReps(6, reserve: 2));
    final weight = 120 * shareForReps(5, reserve: 2);
    expect(estimateOneRepMax(weight, 5, reserve: 2), closeTo(120, 1e-9));
  });

  test('każdy procent ma powtórzenia ze wzoru i zakres z badań', () {
    expect(
      {for (final row in PercentRow.all) row.percent: row.formulaReps},
      {
        100: 1, 95: 2, 90: 3, 85: 5, 80: 8, 75: 10, //
        70: 13, 65: 16, 60: 20, 55: 25, 50: 30,
      },
    );
    expect(
      {for (final row in PercentRow.all) row.percent: row.observed},
      {
        100: null,
        95: IntRange(1, 5),
        90: IntRange(3, 7),
        85: IntRange(5, 9),
        80: IntRange(7, 13),
        75: IntRange(9, 15),
        70: IntRange(12, 18),
        65: IntRange(13, 21),
        60: IntRange(16, 24),
        55: IntRange(17, 27),
        50: IntRange(20, 32),
      },
    );
  });

  test('wzór mieści się w tym, co robią ludzie', () {
    for (final row in PercentRow.all.skip(1)) {
      final observed = row.observed!;
      expect(
        row.formulaReps,
        inInclusiveRange(observed.min, observed.max),
        reason: '${row.percent}%',
      );
    }
  });
}
