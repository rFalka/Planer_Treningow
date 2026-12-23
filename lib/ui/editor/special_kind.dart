import 'package:material_ui/material_ui.dart';

import '../../domain/back_off.dart';
import '../../domain/exercise.dart';
import '../../domain/formatting.dart';
import '../../domain/int_range.dart';
import '../../domain/language.dart';
import '../../domain/plan_notation.dart';
import '../../domain/set_result.dart';
import '../../domain/technique/technique.dart';
import '../../domain/technique/technique_notation.dart';
import 'special_goal.dart';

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
  topSet(Icons.vertical_align_top_rounded),
  restPause(Icons.pause_circle_outline_rounded),
  dropSet(Icons.trending_down_rounded),
  timedReps(Icons.hourglass_bottom_rounded),
  timedAmrap(Icons.timer_outlined),
  emom(Icons.update_rounded);

  const SpecialKind(this.icon);

  factory SpecialKind.of(SpecialGoal goal) => switch (goal) {
    TopSetGoal() => topSet,
    TechniqueGoal(:final technique) => switch (technique) {
      Cluster() => cluster,
      RestPause() => restPause,
      DropSet() => dropSet,
      TimedReps() => timedReps,
      TimedAmrap() => timedAmrap,
      Emom() => emom,
    },
  };

  /// `null`, gdy [exercise] to zwykłe ćwiczenie.
  static SpecialKind? ofExercise(Exercise? exercise) =>
      switch (SpecialGoal.of(exercise)) {
        final goal? => SpecialKind.of(goal),
        null => null,
      };

  final IconData icon;

  String get label => switch (example) {
    TechniqueGoal(:final technique) => technique.name,
    TopSetGoal() => BackOff.name,
  };

  /// Zasady do przeczytania nad polami.
  String get rules => switch (example) {
    TechniqueGoal(:final technique) => technique.rules,
    TopSetGoal() => BackOff.rules,
  };

  Measure get measure => switch (example) {
    TechniqueGoal(:final technique) => technique.measure,
    TopSetGoal() => Measure.reps,
  };

  bool get hasReserve => switch (example) {
    TechniqueGoal(:final technique) => technique.hasReserve,
    TopSetGoal() => true,
  };

  /// Czy serie są wśród [fields], więc osobne pole byłoby zbędne.
  bool get countsSets => this == topSet;

  /// Jedno zdanie do menu.
  String get description => switch (this) {
    cluster => tr(
      'Kilka mini-serii z krótką przerwą w jednej serii, np. 2 + 2 + 2',
      'Several mini-sets with a short rest within one set, e.g. 2 + 2 + 2',
    ),
    topSet => tr(
      'Jedna ciężka seria, a po niej lżejsze, liczone z niej procentem',
      'One heavy set, then lighter ones as a percentage of it',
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

  /// Liczby, od których zaczyna się nowe ćwiczenie.
  SpecialGoal get example => switch (this) {
    cluster => TechniqueGoal(
      Cluster(reps: const [2, 2, 2], pause: const Duration(seconds: 30)),
    ),
    topSet => TopSetGoal(
      sets: 4,
      reps: IntRange(3, 5),
      backOff: BackOff(reps: IntRange(6, 8), reduction: 0.12),
    ),
    restPause => TechniqueGoal(
      RestPause(
        reps: IntRange(12, 15),
        miniSets: 4,
        miniReps: IntRange(3, 5),
        pause: const Duration(seconds: 15),
      ),
    ),
    dropSet => TechniqueGoal(
      DropSet(reps: IntRange(8, 10), drops: 2, reduction: 0.2),
    ),
    timedReps => TechniqueGoal(
      TimedReps(
        count: 3,
        seconds: IntRange(4, 6),
        pause: const Duration(seconds: 5),
      ),
    ),
    timedAmrap => TechniqueGoal(TimedAmrap(const Duration(seconds: 60))),
    emom => TechniqueGoal(Emom(reps: 3, rounds: 10)),
  };

  /// Serie i przerwa na początek nowego ćwiczenia.
  int get usualSets => switch (this) {
    cluster || dropSet || timedReps => 3,
    topSet => 4,
    restPause => 2,
    timedAmrap || emom => 1,
  };

  Duration get usualRest => switch (this) {
    cluster || topSet => const Duration(minutes: 3),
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
      topSet => [
        number(tr('Ciężkie serie', 'Top sets'), tr('np. 1', 'e.g. 1')),
        text(
          tr('Powt. w ciężkich', 'Reps in top sets'),
          tr('np. 3-5', 'e.g. 3-5'),
        ),
        number(tr('Lżejsze serie', 'Back-off sets'), tr('np. 3', 'e.g. 3')),
        text(
          tr('Powt. w lżejszych', 'Back-off reps'),
          tr('np. 6-8', 'e.g. 6-8'),
        ),
        number(tr('Lżejsze o (%)', 'Lighter by (%)'), tr('np. 12', 'e.g. 12')),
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

  /// Teksty pól z liczbami z [goal].
  List<String> write(SpecialGoal goal) => switch (goal) {
    TechniqueGoal(:final technique) => _writeTechnique(technique),
    TopSetGoal(:final sets, :final reps, :final backOff) => [
      '${backOff.topSets}',
      '$reps',
      '${sets - backOff.topSets}',
      '${backOff.reps}',
      formatPercent(backOff.reduction),
    ],
  };

  static List<String> _writeTechnique(Technique technique) {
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

  /// Cel z tekstów pól w kolejności [fields]. Zgłasza błąd, gdy któregoś nie
  /// da się odczytać albo liczby są niemożliwe.
  SpecialGoal read(List<String> texts) {
    // Pusta krótka przerwa znaczy „bez przerwy”, o ile technika na to pozwala.
    Duration pause(String text) =>
        text.trim().isEmpty ? Duration.zero : parseSeconds(text);
    switch (this) {
      case cluster:
        return TechniqueGoal(
          Cluster(reps: parseMiniSets(texts[0]), pause: pause(texts[1])),
        );
      case topSet:
        final (top, lighter) = (parseCount(texts[0]), parseCount(texts[2]));
        return TopSetGoal(
          sets: top + lighter,
          reps: IntRange.parse(texts[1]),
          backOff: BackOff(
            topSets: top,
            reps: IntRange.parse(texts[3]),
            reduction: parsePercent(texts[4]),
          ),
        );
      case restPause:
        final (:count, :range) = parseRepeated(texts[1]);
        return TechniqueGoal(
          RestPause(
            reps: IntRange.parse(texts[0]),
            miniSets: count,
            miniReps: range,
            pause: pause(texts[2]),
          ),
        );
      case dropSet:
        return TechniqueGoal(
          DropSet(
            reps: IntRange.parse(texts[0]),
            drops: parseWhole(texts[1]),
            reduction: parsePercent(texts[2]),
          ),
        );
      case timedReps:
        final (:count, :range) = parseRepeated(texts[0]);
        return TechniqueGoal(
          TimedReps(count: count, seconds: range, pause: pause(texts[1])),
        );
      case timedAmrap:
        return TechniqueGoal(TimedAmrap(parseSeconds(texts[0])));
      case emom:
        return TechniqueGoal(
          Emom(
            reps: parseWhole(texts[0]),
            rounds: parseWhole(texts[1]),
            interval: parseSeconds(texts[2]),
          ),
        );
    }
  }

  /// Zgłasza błąd samego pola [index]: resztę bierze z [example].
  void checkField(int index, String text) =>
      read(write(example)..[index] = text);
}
