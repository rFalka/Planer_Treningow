import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/formatting.dart';
import '../../domain/int_range.dart';
import '../../domain/language.dart';
import '../../domain/technique/technique.dart';
import '../../domain/technique/technique_notation.dart';

/// Pole techniki w kreatorze: podpis, przykład i to, czy wystarczy klawiatura
/// z cyframi.
typedef TechniqueField = ({String label, String hint, bool isNumber});

/// Pozycja menu „Specjalistyczne”: opis techniki, jej pola w formularzu
/// i odczyt tych pól.
///
/// Formularz ćwiczenia i okno zmiany tygodniowej pokazują pola po kolei
/// i nie muszą wiedzieć, której techniki dotyczą.
enum SpecialKind {
  cluster(Icons.more_horiz_rounded),
  restPause(Icons.pause_circle_outline_rounded),
  dropSet(Icons.trending_down_rounded),
  timedReps(Icons.hourglass_bottom_rounded),
  timedAmrap(Icons.timer_outlined),
  emom(Icons.update_rounded);

  const SpecialKind(this.icon);

  factory SpecialKind.of(Technique technique) => switch (technique) {
    Cluster() => cluster,
    RestPause() => restPause,
    DropSet() => dropSet,
    TimedReps() => timedReps,
    TimedAmrap() => timedAmrap,
    Emom() => emom,
  };

  /// `null`, gdy [exercise] to zwykłe ćwiczenie.
  static SpecialKind? ofExercise(Exercise? exercise) => switch (exercise) {
    SpecialExercise(:final technique) => SpecialKind.of(technique),
    _ => null,
  };

  final IconData icon;

  String get label => example.name;

  /// Jedno zdanie do menu.
  String get description => switch (this) {
    cluster => tr(
      'Kilka mini-serii z krótką przerwą w jednej serii, np. 2 + 2 + 2',
      'Several mini-sets with a short rest within one set, e.g. 2 + 2 + 2',
    ),
    restPause => tr(
      'Seria prawie do upadku, a po kilku oddechach krótkie mini-serie',
      'A set almost to failure, then short mini-sets after a few breaths',
    ),
    dropSet => tr(
      'Od razu po serii lżejszy ciężar i dalej, bez przerwy',
      'Right after the set, a lighter weight and on, without rest',
    ),
    timedReps => tr(
      'Izometria albo ekscentryka: np. 3 powtórzenia po 4–6 s w serii',
      'Isometrics or eccentrics: e.g. 3 reps of 4–6 s in a set',
    ),
    timedAmrap => tr(
      'Jak najwięcej powtórzeń, zanim skończy się czas',
      'As many reps as possible before the time is up',
    ),
    emom => tr(
      'Nowa runda co minutę, a reszta minuty na odpoczynek',
      'A new round every minute, with the rest of the minute to recover',
    ),
  };

  /// Technika, od której zaczyna się nowe ćwiczenie.
  Technique get example => switch (this) {
    cluster => Cluster(
      reps: const [2, 2, 2],
      pause: const Duration(seconds: 30),
    ),
    restPause => RestPause(
      reps: IntRange(12, 15),
      miniSets: 4,
      miniReps: IntRange(3, 5),
      pause: const Duration(seconds: 15),
    ),
    dropSet => DropSet(reps: IntRange(8, 10), drops: 2, reduction: 0.2),
    timedReps => TimedReps(
      count: 3,
      seconds: IntRange(4, 6),
      pause: const Duration(seconds: 5),
    ),
    timedAmrap => TimedAmrap(const Duration(seconds: 60)),
    emom => Emom(reps: 3, rounds: 10),
  };

  /// Serie i przerwa na początek nowego ćwiczenia.
  int get usualSets => switch (this) {
    cluster || dropSet || timedReps => 3,
    restPause => 2,
    timedAmrap || emom => 1,
  };

  Duration get usualRest => switch (this) {
    cluster => const Duration(minutes: 3),
    emom => Duration.zero,
    _ => const Duration(minutes: 2),
  };

  List<TechniqueField> get fields {
    TechniqueField number(String label, String hint) =>
        (label: label, hint: hint, isNumber: true);
    TechniqueField text(String label, String hint) =>
        (label: label, hint: hint, isNumber: false);
    final pause = number(
      tr('Krótka przerwa (s)', 'Short rest (s)'),
      tr('np. 30', 'e.g. 30'),
    );
    final reps = text(tr('Powtórzenia', 'Reps'), tr('np. 8-10', 'e.g. 8-10'));
    return switch (this) {
      cluster => [
        text(tr('Mini-serie', 'Mini-sets'), tr('np. 2-2-2', 'e.g. 2-2-2')),
        pause,
      ],
      restPause => [
        text(
          tr('Pierwsza część (powt.)', 'First part (reps)'),
          tr('np. 12-15', 'e.g. 12-15'),
        ),
        text(tr('Mini-serie', 'Mini-sets'), tr('np. 4 x 3-5', 'e.g. 4 x 3-5')),
        pause,
      ],
      dropSet => [
        reps,
        number(tr('Zrzuty', 'Drops'), tr('np. 2', 'e.g. 2')),
        number(
          tr('Każdy lżejszy o (%)', 'Each lighter by (%)'),
          tr('np. 20', 'e.g. 20'),
        ),
      ],
      timedReps => [
        text(
          tr('Powtórzenia i sekundy', 'Reps and seconds'),
          tr('np. 3 x 4-6', 'e.g. 3 x 4-6'),
        ),
        pause,
      ],
      timedAmrap => [
        number(tr('Czas (s)', 'Time (s)'), tr('np. 60', 'e.g. 60')),
      ],
      emom => [
        number(
          tr('Powtórzenia w rundzie', 'Reps per round'),
          tr('np. 3', 'e.g. 3'),
        ),
        number(tr('Rundy', 'Rounds'), tr('np. 10', 'e.g. 10')),
        number(
          tr('Nowa runda co (s)', 'New round every (s)'),
          tr('np. 60', 'e.g. 60'),
        ),
      ],
    };
  }

  /// Teksty pól z liczbami z [technique].
  List<String> write(Technique technique) {
    String seconds(Duration time) => '${time.inSeconds}';
    return switch (technique) {
      Cluster(:final reps, :final pause) => [reps.join('-'), seconds(pause)],
      RestPause(:final reps, :final miniSets, :final miniReps, :final pause) =>
        ['$reps', '$miniSets x $miniReps', seconds(pause)],
      DropSet(:final reps, :final drops, :final reduction) => [
        '$reps',
        '$drops',
        formatPercent(reduction),
      ],
      TimedReps(count: final reps, seconds: final range, :final pause) => [
        '$reps x $range',
        seconds(pause),
      ],
      TimedAmrap(:final time) => [seconds(time)],
      Emom(:final reps, :final rounds, :final interval) => [
        '$reps',
        '$rounds',
        seconds(interval),
      ],
    };
  }

  /// Technika z tekstów pól w kolejności [fields]. Zgłasza błąd, gdy któregoś
  /// nie da się odczytać albo liczby są niemożliwe.
  Technique read(List<String> texts) {
    // Pusta krótka przerwa znaczy „bez przerwy”, o ile technika na to pozwala.
    Duration pause(String text) =>
        text.trim().isEmpty ? Duration.zero : parseSeconds(text);
    switch (this) {
      case cluster:
        return Cluster(reps: parseMiniSets(texts[0]), pause: pause(texts[1]));
      case restPause:
        final (:count, :range) = parseRepeated(texts[1]);
        return RestPause(
          reps: IntRange.parse(texts[0]),
          miniSets: count,
          miniReps: range,
          pause: pause(texts[2]),
        );
      case dropSet:
        return DropSet(
          reps: IntRange.parse(texts[0]),
          drops: parseWhole(texts[1]),
          reduction: parsePercent(texts[2]),
        );
      case timedReps:
        final (:count, :range) = parseRepeated(texts[0]);
        return TimedReps(count: count, seconds: range, pause: pause(texts[1]));
      case timedAmrap:
        return TimedAmrap(parseSeconds(texts[0]));
      case emom:
        return Emom(
          reps: parseWhole(texts[0]),
          rounds: parseWhole(texts[1]),
          interval: parseSeconds(texts[2]),
        );
    }
  }

  /// Zgłasza błąd samego pola [index]: resztę bierze z [example].
  void checkField(int index, String text) =>
      read(write(example)..[index] = text);
}
