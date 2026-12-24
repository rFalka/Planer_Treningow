import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/ramp_up.dart';
import 'package:planer_treningow/domain/ramp_up_draft.dart';

void main() {
  List<RampSetDraft> draftsOf(String text) => [
    for (final set in RampUp.parse(text, barKg: 20).sets) RampSetDraft.of(set),
  ];

  Matcher failsWith(String message) => throwsA(
    isA<CellException>().having((error) => error.message, 'message', message),
  );

  test('każdy rodzaj ciężaru przechodzi przez komórki bez zmian', () {
    const text = '10 bar, 8 BW, 6 @ 60%, 3 @ 82.5 kg';
    final drafts = draftsOf(text);
    expect(
      [for (final set in drafts) (set.reps, set.weight, set.unit)],
      [
        ('10', '', RampUnit.bar),
        ('8', '', RampUnit.bodyweight),
        ('6', '60', RampUnit.percent),
        ('3', '82,5', RampUnit.kilograms),
      ],
    );
    final read = RampSetDraft.readAll(drafts, barKg: 15);
    expect(read.toString(), text);
    expect(read?.barKg, 15);
  });

  test('bez wierszy nie ma serii rozgrzewkowych', () {
    expect(RampSetDraft.readAll(const [], barKg: 20), isNull);
  });

  test('zmiana jednostki zachowuje liczbę, a wiersz zostaje ten sam', () {
    final set = RampSetDraft(reps: '5', weight: '60');
    final fixed = set.copyWith(unit: RampUnit.kilograms);
    expect(fixed.id, set.id);
    expect(fixed.read().toString(), '5 @ 60 kg');
    // Liczba wraca także po przejściu przez samą sztangę.
    expect(
      fixed
          .copyWith(unit: RampUnit.bar)
          .copyWith(unit: RampUnit.percent)
          .read()
          .toString(),
      '5 @ 60%',
    );
  });

  test('błąd mówi krótko, co można wpisać', () {
    for (final reps in ['', '0', '100', '5,5']) {
      expect(() => RampSetDraft.readReps(reps), failsWith('Od 1 do 99.'));
    }
    final percent = RampSetDraft(reps: '5');
    for (final weight in ['', '0', '101', '62,5']) {
      expect(() => percent.readLoad(weight), failsWith('Od 1 do 100%.'));
    }
    final kilograms = percent.copyWith(unit: RampUnit.kilograms);
    for (final weight in ['', '0', '1001', '1:30']) {
      expect(() => kilograms.readLoad(weight), failsWith('Od 0,5 do 1000 kg.'));
    }
  });

  test('kilogramy są dokładne do 10 g', () {
    final set = RampSetDraft(reps: '3', unit: RampUnit.kilograms);
    expect(set.copyWith(weight: '41.256').read().toString(), '3 @ 41.26 kg');
    expect(set.copyWith(weight: ' 40,0 ').read().toString(), '3 @ 40 kg');
  });
}
