part of 'set_pattern.dart';

/// Lżejsze serie po jednej albo kilku ciężkich, np. 1 × 3–5 powt., a potem
/// 3 × 6–8 powt. ciężarem mniejszym o 12%.
///
/// Ile serii ma całe ćwiczenie, wie ćwiczenie. Dzięki temu lżejszy tydzień
/// albo zmiana tygodniowa skraca serie tak samo jak zwykle, od końca.
class BackOff extends SetPattern {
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

  @override
  String get name => 'Top set + back-off';

  @override
  String get rules => tr(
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

  /// Ile z [sets] serii jest ciężkich. Gdy serii ubywa, np. w lżejszym
  /// tygodniu, co najmniej jedna zostaje lżejsza, o ile są dwie.
  int _topOf(int sets) => math.min(topSets, math.max(1, sets - 1));

  @override
  List<PlacedSet> layout(int sets, IntRange topReps) {
    final top = PatternSet(reps: topReps);
    final lighter = PatternSet(reps: reps, share: 1 - reduction);
    return [
      for (var index = 0; index < sets; index++)
        index < _topOf(sets)
            ? (place: SetPlace.top, set: top)
            : (place: SetPlace.after, set: lighter),
    ];
  }

  @override
  List<String> describe(int sets, IntRange topReps) {
    final top = _topOf(sets);
    return [
      '$top × ${formatReps(topReps)}',
      if (sets > top) '${sets - top} × $goal',
    ];
  }

  @override
  String labelOf(SetPlace place) =>
      place == SetPlace.top ? 'top set' : 'back-off';

  @override
  bool isComparableWith(SetPattern other) =>
      other is BackOff && other.reps == reps;

  @override
  bool operator ==(Object other) =>
      other is BackOff &&
      other.topSets == topSets &&
      other.reps == reps &&
      other.reduction == reduction;

  @override
  int get hashCode => Object.hash(topSets, reps, reduction);
}
