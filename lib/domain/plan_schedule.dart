import 'training_break.dart';
import 'training_week.dart';

/// Kiedy ćwiczący robi kolejne tygodnie planu.
///
/// Plan zaczyna się w poniedziałek [start], a dalej liczy kalendarz. Tydzień
/// bez treningu można powtórzyć ([repeated]): cała reszta planu przesuwa się
/// wtedy o tydzień. Niezmienne: zmiana to nowy obiekt.
class PlanSchedule {
  PlanSchedule({
    required this.start,
    Iterable<TrainingWeek> repeated = const [],
    Iterable<TrainingWeek> passed = const [],
  }) : repeated = Set.unmodifiable(repeated),
       passed = Set.unmodifiable(passed);

  /// Pierwszy tydzień planu.
  final TrainingWeek start;

  /// Tygodnie kalendarza bez treningu, po których plan wrócił do tego samego
  /// tygodnia.
  final Set<TrainingWeek> repeated;

  /// Tygodnie kalendarza bez treningu, po których ćwiczący przeszedł dalej.
  /// Pamięta się je, żeby aplikacja nie pytała drugi raz.
  final Set<TrainingWeek> passed;

  /// Numer tygodnia planu w tygodniu kalendarza [week]: od 1, a przed
  /// startem 0 i mniej. Powtórzony tydzień ma ten sam numer co następny.
  int numberIn(TrainingWeek week) {
    final weeks = calendarDays(start.monday, week.monday) ~/ 7;
    final repeats = repeated.where(
      (repeat) => !repeat.isBefore(start) && repeat.isBefore(week),
    );
    return weeks - repeats.length + 1;
  }

  /// Tydzień kalendarza, w którym wypada tydzień planu [number].
  TrainingWeek weekOf(int number) {
    var week = start;
    var left = number;
    while (true) {
      if (!repeated.contains(week)) left--;
      if (left <= 0) return week;
      week = week.next;
    }
  }

  /// Po powtórzeniu tygodni [weeks].
  PlanSchedule withRepeated(Iterable<TrainingWeek> weeks) => PlanSchedule(
    start: start,
    repeated: {...repeated, ...weeks},
    passed: passed,
  );

  /// Po przejściu dalej mimo tygodni bez treningu [weeks].
  PlanSchedule withPassed(Iterable<TrainingWeek> weeks) => PlanSchedule(
    start: start,
    repeated: repeated,
    passed: {...passed, ...weeks},
  );

  @override
  bool operator ==(Object other) =>
      other is PlanSchedule &&
      other.start == start &&
      _same(other.repeated, repeated) &&
      _same(other.passed, passed);

  static bool _same(Set<TrainingWeek> first, Set<TrainingWeek> second) =>
      first.length == second.length && first.containsAll(second);

  @override
  int get hashCode => Object.hash(
    start,
    Object.hashAllUnordered(repeated),
    Object.hashAllUnordered(passed),
  );
}
