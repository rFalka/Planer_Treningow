part of 'technique.dart';

/// Klaster: seria z kilku krótkich mini-serii tym samym ciężarem, z krótką
/// przerwą między nimi, np. 2 + 2 + 2 co 30 s.
class Cluster extends PausedTechnique {
  Cluster({required List<int> reps, required this.pause})
    : reps = List.unmodifiable(reps) {
    Technique._check(
      reps.length >= 2 && reps.length <= maxParts,
      tr(
        'Klaster ma od 2 do $maxParts mini-serii.',
        'A cluster has 2 to $maxParts mini-sets.',
      ),
    );
    Technique._check(
      reps.every((count) => count >= 1 && count <= 50),
      tr('Mini-seria ma od 1 do 50 powtórzeń.', 'A mini-set has 1 to 50 reps.'),
    );
    Technique._checkPause(pause, min: const Duration(seconds: 1));
  }

  static const maxParts = 12;

  /// Powtórzenia w kolejnych mini-seriach.
  final List<int> reps;

  @override
  final Duration pause;

  @override
  String get name => tr('Klaster', 'Cluster set');

  @override
  String get rules => tr(
    'Jedna seria to kilka mini-serii tym samym ciężarem. Po każdej odpocznij '
        'tyle, ile odliczy zegar, a długą przerwę zrób dopiero po całej '
        'serii. RIR dotyczy ostatniej mini-serii.',
    'One set is several mini-sets with the same weight. After each one, rest '
        'as long as the timer counts, and take the long rest only after the '
        'whole set. RIR refers to the last mini-set.',
  );

  @override
  String get goal => formatReps('(${_repsText(reps)})');

  static String _repsText(List<int> reps) =>
      reps.length > 4 && reps.every((count) => count == reps.first)
      ? '${reps.length} × ${reps.first}'
      : reps.join(' + ');

  @override
  String get detail => tr(
    '${formatDuration(pause)} między mini-seriami',
    '${formatDuration(pause)} between mini-sets',
  );

  @override
  List<int> get plannedParts => reps;

  @override
  String partName(int index) =>
      tr('Mini-seria ${index + 1}', 'Mini-set ${index + 1}');

  @override
  String partGoal(int index) => formatReps(reps[index]);

  @override
  bool isFull(SetResult result) => Technique._reaches(result, reps);

  @override
  Cluster get halved => Cluster(
    reps: reps.take(math.max(2, (reps.length + 1) ~/ 2)).toList(),
    pause: pause,
  );

  @override
  bool operator ==(Object other) =>
      other is Cluster &&
      other.pause == pause &&
      other.reps.join('-') == reps.join('-');

  @override
  int get hashCode => Object.hash(pause, Object.hashAll(reps));
}
