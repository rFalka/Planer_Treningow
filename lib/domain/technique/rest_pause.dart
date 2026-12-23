part of 'technique.dart';

/// Rest-pause i myo-reps: pierwsza część blisko upadku, a po kilku oddechach
/// krótkie mini-serie tym samym ciężarem, dopóki starcza sił.
class RestPause extends PausedTechnique {
  RestPause({
    required this.reps,
    required this.miniSets,
    required this.miniReps,
    required this.pause,
  }) {
    Technique._check(
      miniSets >= 1 && miniSets <= 20,
      tr('Mini-serii może być od 1 do 20.', 'There can be 1 to 20 mini-sets.'),
    );
    Technique._checkPause(pause, min: const Duration(seconds: 1));
  }

  /// Powtórzenia w pierwszej części.
  final IntRange reps;

  /// Największa liczba mini-serii. Można skończyć wcześniej.
  final int miniSets;
  final IntRange miniReps;

  @override
  final Duration pause;

  @override
  String get name => 'Rest-pause / myo-reps';

  @override
  String get rules => tr(
    'Zrób pierwszą część prawie do upadku. Potem odpoczywaj tyle, ile odliczy '
        'zegar, i dokładaj mini-serie tym samym ciężarem. Skończ, gdy '
        'zabraknie powtórzeń z planu.',
    'Do the first part almost to failure. Then rest as long as the timer '
        'counts and add mini-sets with the same weight. Stop when you cannot '
        'reach the planned reps.',
  );

  @override
  String get goal => formatReps('($reps + $miniSets × $miniReps)');

  @override
  String get detail => tr(
    '${formatDuration(pause)} między mini-seriami',
    '${formatDuration(pause)} between mini-sets',
  );

  @override
  List<int> get plannedParts => [
    reps.min,
    ...List.filled(miniSets, miniReps.min),
  ];

  @override
  String partName(int index) => index == 0
      ? tr('Pierwsza część', 'First part')
      : tr('Mini-seria $index', 'Mini-set $index');

  @override
  String partGoal(int index) => formatReps(index == 0 ? reps : miniReps);

  @override
  bool isFull(SetResult result) => Technique._reaches(result, [
    reps.max,
    ...List.filled(miniSets, miniReps.max),
  ]);

  @override
  RestPause get halved => RestPause(
    reps: reps,
    miniSets: (miniSets + 1) ~/ 2,
    miniReps: miniReps,
    pause: pause,
  );

  @override
  bool operator ==(Object other) =>
      other is RestPause &&
      other.reps == reps &&
      other.miniSets == miniSets &&
      other.miniReps == miniReps &&
      other.pause == pause;

  @override
  int get hashCode => Object.hash(reps, miniSets, miniReps, pause);
}
