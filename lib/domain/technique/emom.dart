part of 'technique.dart';

/// EMOM (every minute on the minute): na początku każdej rundy zadane
/// powtórzenia, a do końca rundy odpoczynek.
class Emom extends ClockedTechnique {
  Emom({
    required this.reps,
    required this.rounds,
    this.interval = const Duration(minutes: 1),
  }) {
    Technique._check(
      reps >= 1 && reps <= 100,
      tr(
        'W rundzie może być od 1 do 100 powtórzeń.',
        'A round can have 1 to 100 reps.',
      ),
    );
    Technique._check(
      rounds >= 2 && rounds <= 60,
      tr('Rund może być od 2 do 60.', 'There can be 2 to 60 rounds.'),
    );
    Technique._check(
      interval >= const Duration(seconds: 10) &&
          interval <= const Duration(minutes: 10),
      tr(
        'Runda może trwać od 10 s do 10 min.',
        'A round can last from 10 s to 10 min.',
      ),
    );
  }

  final int reps;
  final int rounds;

  /// Co ile zaczyna się nowa runda.
  final Duration interval;

  @override
  String get name => 'EMOM';

  @override
  String get rules => tr(
    'Na początku każdej rundy zrób zadane powtórzenia, a do jej końca '
        'odpoczywaj. Im szybciej skończysz, tym dłuższa przerwa. Zegar sam '
        'zaczyna kolejne rundy.',
    'Do the planned reps at the start of every round and rest until it ends. '
        'The faster you finish, the longer the rest. The timer starts the '
        'next rounds by itself.',
  );

  @override
  String get goal => tr(
    '$rounds × $reps powt. co ${formatDuration(interval)}',
    '$rounds × ${formatReps(reps)} every ${formatDuration(interval)}',
  );

  @override
  bool get isWholeTask => true;

  /// Rundy prowadzi zegar, więc w przerwie nie ma czasu na inne ćwiczenie.
  @override
  bool get canBeGrouped => false;

  @override
  List<int> get plannedParts => List.filled(rounds, reps);

  @override
  String partName(int index) => tr('Runda ${index + 1}', 'Round ${index + 1}');

  @override
  String get partGoal => formatReps(reps);

  @override
  EnduranceProtocol protocolAfter(Duration preparation) => EnduranceProtocol(
    warmUp: ClockedTechnique._warmUp(preparation),
    main: [
      IntervalPart(lengths: [SegmentLength.time(interval)], repeats: rounds),
    ],
  );

  @override
  bool isFull(SetResult result) =>
      Technique._reaches(result, List.filled(rounds, reps));

  @override
  Emom get halved => Emom(
    reps: reps,
    rounds: math.max(2, (rounds + 1) ~/ 2),
    interval: interval,
  );

  @override
  bool operator ==(Object other) =>
      other is Emom &&
      other.reps == reps &&
      other.rounds == rounds &&
      other.interval == interval;

  @override
  int get hashCode => Object.hash(reps, rounds, interval);
}
