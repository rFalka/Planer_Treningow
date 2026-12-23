part of 'technique.dart';

/// AMRAP na czas: jak najwięcej powtórzeń, zanim zegar dojdzie do zera.
///
/// To co innego niż seria AMRAP w zwykłym ćwiczeniu, którą kończy upadek.
class TimedAmrap extends Technique {
  TimedAmrap(this.time) {
    Technique._check(
      time >= const Duration(seconds: 5) && time <= const Duration(hours: 1),
      tr(
        'AMRAP może trwać od 5 s do 60 min.',
        'An AMRAP can last from 5 s to 60 min.',
      ),
    );
  }

  final Duration time;

  @override
  String get name => tr('AMRAP na czas', 'Timed AMRAP');

  @override
  String get rules => tr(
    'Zrób jak najwięcej powtórzeń, zanim skończy się czas. Możesz odpocząć, '
        'kiedy chcesz, ale zegar biegnie dalej. Porównuj tylko próby z tym '
        'samym czasem i ciężarem.',
    'Do as many reps as you can before the time is up. You can rest whenever '
        'you like, but the clock keeps running. Only compare attempts with '
        'the same time and weight.',
  );

  @override
  String get goal => tr(
    'maks. powt. w ${formatDuration(time)}',
    'max reps in ${formatDuration(time)}',
  );

  @override
  Duration get countdown => time;

  @override
  bool get hasReserve => false;

  @override
  bool get isWholeTask => true;

  @override
  List<int> get plannedParts => const [];

  @override
  String partName(int index) => name;

  /// Tu poprawia się wynik, a nie dochodzi do granicy, więc podpowiedzi
  /// cięższego ciężaru nie ma.
  @override
  bool isFull(SetResult result) => false;

  @override
  TimedAmrap get halved => TimedAmrap(
    Duration(seconds: math.max(5, (time.inSeconds / 10).round() * 5)),
  );

  @override
  bool operator ==(Object other) => other is TimedAmrap && other.time == time;

  @override
  int get hashCode => time.hashCode;
}
