import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/training_break.dart';

final _today = DateTime(2026, 12, 21, 18);

TrainingBreak? _after(int days) =>
    TrainingBreak.between(_today.subtract(Duration(days: days)), _today);

void main() {
  test('do 7 dni to nie przerwa', () {
    expect(_after(7), isNull);
    expect(_after(0), isNull);
    expect(TrainingBreak.between(null, _today), isNull);
  });

  test('8–14 dni to tydzień przerwy i 5%', () {
    for (final days in [8, 14]) {
      final pause = _after(days)!;
      expect(pause.weeks, 1);
      expect(pause.reduction, closeTo(0.05, 1e-9));
      expect(pause.percentText, '5');
    }
  });

  test('każdy kolejny tydzień dokłada 2,5%', () {
    expect(_after(15)!.weeks, 2);
    expect(_after(15)!.reduction, closeTo(0.075, 1e-9));
    expect(_after(15)!.percentText, '7,5');
    expect(_after(21)!.weeks, 2);
    expect(_after(22)!.reduction, closeTo(0.10, 1e-9));
  });

  test('po bardzo długiej przerwie najwyżej 30%', () {
    expect(_after(365)!.reduction, TrainingBreak.maxReduction);
  });

  test('liczy dni kalendarzowe, nie godziny', () {
    final lateEvening = DateTime(2026, 12, 13, 23, 30);
    final morning = DateTime(2026, 12, 21, 7);
    expect(TrainingBreak.between(lateEvening, morning)!.days, 8);
  });
}
