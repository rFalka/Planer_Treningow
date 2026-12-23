import 'errors.dart';
import 'formatting.dart';
import 'int_range.dart';
import 'language.dart';

/// Lżejsze serie po jednej albo kilku ciężkich, np. 1 × 3–5 powt., a potem
/// 3 × 6–8 powt. ciężarem mniejszym o 12%.
///
/// Ile serii ma całe ćwiczenie, wie ćwiczenie. Dzięki temu lżejszy tydzień
/// albo zmiana tygodniowa skraca serie tak samo jak zwykle, od końca.
class BackOff {
  BackOff({required this.reps, required this.reduction, this.topSets = 1}) {
    if (topSets < 1) {
      throw ValidationException(
        tr(
          'Przed lżejszymi seriami musi być co najmniej jedna ciężka.',
          'There must be at least one heavy set before the lighter ones.',
        ),
      );
    }
    if (!(reduction >= minReduction && reduction <= maxReduction)) {
      throw ValidationException(
        tr(
          'Lżejsze serie mogą być o ${formatPercent(minReduction)}–'
              '${formatPercent(maxReduction)}% lżejsze.',
          'The back-off sets can be ${formatPercent(minReduction)}–'
              '${formatPercent(maxReduction)}% lighter.',
        ),
      );
    }
  }

  static const minReduction = 0.02;
  static const maxReduction = 0.6;

  /// Ile pierwszych serii jest ciężkich.
  final int topSets;

  /// Powtórzenia w lżejszych seriach.
  final IntRange reps;

  /// O jaki ułamek lżejsze serie są lżejsze od najcięższej z tego dnia.
  final double reduction;

  static String get name => 'Top set + back-off';

  static String get rules => tr(
    'Najpierw ciężka seria (top set), a po niej lżejsze (back-off), zwykle na '
        'więcej powtórzeń. Ciężar lżejszych aplikacja liczy z najcięższej '
        'serii tego dnia, więc sam pasuje do formy. O podniesieniu ciężaru '
        'decyduje tylko ciężka seria.',
    'First a heavy set (the top set), then lighter ones (back-off sets), '
        'usually for more reps. The app works out their weight from the '
        'heaviest set of the day, so it follows your form. Only the top set '
        'decides when the weight goes up.',
  );

  /// Cel lżejszej serii, np. „6–8 powt. −12%”.
  String get goal => '${formatReps(reps)} −${formatPercent(reduction)}%';

  @override
  bool operator ==(Object other) =>
      other is BackOff &&
      other.topSets == topSets &&
      other.reps == reps &&
      other.reduction == reduction;

  @override
  int get hashCode => Object.hash(topSets, reps, reduction);
}
