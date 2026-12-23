part of 'technique.dart';

/// Drop set: po pierwszej części od razu lżejszy ciężar i dalej, bez przerwy.
class DropSet extends Technique {
  DropSet({required this.reps, required this.drops, required this.reduction}) {
    Technique._check(
      drops >= 1 && drops <= 6,
      tr('Zrzutów może być od 1 do 6.', 'There can be 1 to 6 drops.'),
    );
    Technique._check(
      reduction >= 0.05 && reduction <= 0.6,
      tr(
        'Zrzut może być od 5 do 60% lżejszy.',
        'A drop can be 5 to 60% lighter.',
      ),
    );
  }

  /// Powtórzenia z pełnym ciężarem.
  final IntRange reps;

  /// Ile razy zdejmuje się ciężar.
  final int drops;

  /// O jaki ułamek każdy zrzut jest lżejszy od poprzedniego ciężaru.
  final double reduction;

  @override
  String get name => 'Drop set';

  @override
  String get rules => tr(
    'Zrób powtórzenia z pełnym ciężarem, od razu zdejmij część i rób dalej, '
        'prawie do upadku. Powtórz to przy każdym zrzucie. Ciężary zrzutów '
        'aplikacja liczy z pierwszego.',
    'Do the reps with the full weight, take some off right away and keep '
        'going, almost to failure. Repeat for every drop. The app works out '
        'the drop weights from the first one.',
  );

  @override
  String get goal {
    final noun = nounFor(
      drops,
      tr('zrzut', 'drop'),
      tr('zrzuty', 'drops'),
      tr('zrzutów', 'drops'),
    );
    return '${formatReps(reps)} + $drops $noun −${formatPercent(reduction)}%';
  }

  @override
  List<int> get plannedParts => List.filled(drops + 1, reps.min);

  @override
  String partName(int index) => index == 0
      ? tr('Pełny ciężar', 'Full weight')
      : tr('Zrzut $index', 'Drop $index');

  /// Ciężary kolejnych części, gdy pierwsza ma [firstKg]. W ćwiczeniu z masą
  /// ciała ułamek liczy się od masy ciała [bodyKg] z obciążeniem.
  List<double> weightsFrom(
    double firstKg, {
    required double stepKg,
    double bodyKg = 0,
  }) {
    final weights = [firstKg];
    for (var drop = 0; drop < drops; drop++) {
      weights.add(
        reducedLoad(weights.last, reduction, stepKg: stepKg, bodyKg: bodyKg),
      );
    }
    return weights;
  }

  /// Drop set jest pełny, gdy pierwsza część doszła do górnej granicy, bo
  /// zrzuty nie mają celu powtórzeń.
  @override
  bool isFull(SetResult result) =>
      Technique._reaches(result, [reps.max, ...List.filled(drops, 1)]);

  @override
  DropSet get halved =>
      DropSet(reps: reps, drops: (drops + 1) ~/ 2, reduction: reduction);

  @override
  bool operator ==(Object other) =>
      other is DropSet &&
      other.reps == reps &&
      other.drops == drops &&
      other.reduction == reduction;

  @override
  int get hashCode => Object.hash(reps, drops, reduction);
}
