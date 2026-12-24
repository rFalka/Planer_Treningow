part of 'technique.dart';

/// Kilka powtórzeń na czas w jednej serii, np. 3 × 4–6 s: zatrzymania
/// w izometrii albo powolne opuszczanie.
class TimedReps extends ClockedTechnique {
  TimedReps({
    required this.count,
    required this.seconds,
    this.pause = Duration.zero,
  }) {
    Technique._check(
      count >= 1 && count <= 30,
      tr(
        'Powtórzeń na czas może być od 1 do 30.',
        'There can be 1 to 30 timed reps.',
      ),
    );
    Technique._check(
      seconds.max <= 600,
      tr(
        'Powtórzenie może trwać najwyżej 10 min.',
        'A rep can last at most 10 min.',
      ),
    );
    Technique._checkPause(pause);
  }

  final int count;

  /// Czas jednego powtórzenia. Zegar odlicza górną granicę.
  final IntRange seconds;

  /// Przerwa między powtórzeniami; zero, gdy idą jedno po drugim.
  final Duration pause;

  @override
  String get name => tr('Powtórzenia na czas', 'Timed reps');

  @override
  String get rules => tr(
    'Każde powtórzenie trwa kilka sekund: zatrzymanie w izometrii albo '
        'powolne opuszczanie. Zegar prowadzi przez całą serię, a na koniec '
        'poprawiasz te, które były krótsze.',
    'Every rep lasts a few seconds: an isometric hold or a slow lowering. '
        'The timer leads you through the whole set, and at the end you '
        'correct the reps that were shorter.',
  );

  @override
  Measure get measure => Measure.seconds;

  @override
  String get goal => '($count × $seconds s)';

  @override
  String? get detail => pause == Duration.zero
      ? null
      : tr(
          '${formatDuration(pause)} między powtórzeniami',
          '${formatDuration(pause)} between reps',
        );

  @override
  List<int> get plannedParts => List.filled(count, seconds.max);

  @override
  String partName(int index) =>
      tr('Powtórzenie ${index + 1}', 'Rep ${index + 1}');

  @override
  String get partGoal => '$seconds s';

  @override
  EnduranceProtocol protocolAfter(Duration preparation) => EnduranceProtocol(
    warmUp: ClockedTechnique._warmUp(preparation),
    main: [
      IntervalPart(
        lengths: [SegmentLength.time(Duration(seconds: seconds.max))],
        repeats: count,
        recovery: count > 1 && pause > Duration.zero
            ? (length: SegmentLength.time(pause), intensity: null)
            : null,
      ),
    ],
  );

  @override
  bool isFull(SetResult result) =>
      Technique._reaches(result, List.filled(count, seconds.max));

  @override
  TimedReps get halved =>
      TimedReps(count: (count + 1) ~/ 2, seconds: seconds, pause: pause);

  @override
  bool operator ==(Object other) =>
      other is TimedReps &&
      other.count == count &&
      other.seconds == seconds &&
      other.pause == pause;

  @override
  int get hashCode => Object.hash(count, seconds, pause);
}
