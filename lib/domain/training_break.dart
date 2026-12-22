import 'dart:math' as math;

/// Przerwa w treningach (pełna, nie lżejszy tydzień) i o ile po niej
/// zmniejszyć ciężary.
///
/// Zasada trenera: po tygodniu przerwy ciężary są o 5% niższe niż przed nią,
/// a każdy kolejny tydzień przerwy dokłada 2,5%. 8–14 dni to tydzień
/// przerwy, 15–21 dni dwa tygodnie i tak dalej. Jak ulga maleje w kolejnych
/// tygodniach, liczy `Comeback`.
class TrainingBreak {
  const TrainingBreak._(this.days);

  /// Przerwa między ostatnim treningiem [last] a dzisiejszym [today]; `null`,
  /// gdy nie było treningu albo minęło mniej niż 8 dni.
  static TrainingBreak? between(DateTime? last, DateTime today) {
    if (last == null) return null;
    final days = calendarDays(last, today);
    return days < minDays ? null : TrainingBreak._(days);
  }

  /// Dni kalendarzowe od ostatniego treningu.
  final int days;

  static const minDays = 8;
  static const firstReduction = 0.05;
  static const reductionPerWeek = 0.025;

  /// Najwyżej tyle, żeby po bardzo długiej przerwie nie zejść do zera.
  static const maxReduction = 0.30;

  /// Pełne tygodnie przerwy według zasady trenera.
  int get weeks => (days - minDays) ~/ 7 + 1;

  /// Ułamek, o który zmniejsza się ciężary, np. 0,075 po dwóch tygodniach.
  double get reduction =>
      math.min(maxReduction, firstReduction + reductionPerWeek * (weeks - 1));
}

/// Dni kalendarzowe między datami, bez względu na godziny i zmianę czasu.
int calendarDays(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;
