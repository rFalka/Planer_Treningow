import 'errors.dart';
import 'language.dart';
import 'lighter_week.dart';
import 'strength_test.dart';
import 'workout.dart';

/// Blok planu: kilka tygodni z tymi samymi treningami, np. „Akumulacja” na 4
/// tygodnie. Plan bez podziału na tygodnie to jeden blok, który się nie
/// kończy ([weeks] to wtedy `null`).
class PlanBlock {
  PlanBlock({
    this.name = '',
    this.weeks,
    this.isDeload = false,
    List<Workout> workouts = const [],
    List<BlockTest> tests = const [],
  }) : workouts = List.unmodifiable(workouts),
       tests = List.unmodifiable(tests) {
    if (weeks case final weeks? when weeks < 1 || weeks > maxWeeks) {
      throw ValidationException(
        tr(
          'Blok może mieć od 1 do $maxWeeks tygodni.',
          'A block can have 1 to $maxWeeks weeks.',
        ),
      );
    }
  }

  static const maxWeeks = 52;

  /// Nazwa bloku, np. „Akumulacja”; pusta, gdy trener jej nie podał.
  final String name;

  /// Liczba tygodni; `null` w planie bez podziału na tygodnie.
  final int? weeks;

  /// Czy to tydzień lżejszy z założenia. Progresja wtedy czeka, a sygnały
  /// zastoju i spadku go pomijają.
  final bool isDeload;

  /// Czy przy nazwie trzeba dopisać, że to deload. Nazwa zwykle już to mówi.
  bool get needsDeloadMark =>
      isDeload && !name.toLowerCase().contains('deload');

  final List<Workout> workouts;

  /// Testy, które przesuwają się razem z planem.
  final List<BlockTest> tests;

  /// Treningi w postaci na tydzień [week] bloku, licząc od 1.
  List<Workout> workoutsIn(int week) => [
    for (final workout in workouts) workout.inWeek(week),
  ];

  /// Początek następnego bloku: treningi takie, jakie są w ostatnim tygodniu
  /// tego.
  PlanBlock next() => PlanBlock(weeks: weeks, workouts: workoutsIn(weeks ?? 1));

  /// Tydzień deloadu po tym bloku: serie i RIR jak w lżejszym tygodniu,
  /// a ćwiczenia izolowane zostają. Trener poprawia go potem po swojemu.
  PlanBlock deload() => PlanBlock(
    name: 'Deload',
    weeks: 1,
    isDeload: true,
    workouts: [
      for (final workout in workoutsIn(weeks ?? 1))
        workout.withExercises(WorkoutPhase.main, [
          for (final exercise in workout.exercisesIn(WorkoutPhase.main))
            LighterWeek.lighten(exercise),
        ]),
    ],
  );

  /// Kopia ze zmianami; [weeks] podaje się jako funkcję, bo `null` też jest
  /// wartością.
  PlanBlock copyWith({
    String? name,
    int? Function()? weeks,
    bool? isDeload,
    List<Workout>? workouts,
    List<BlockTest>? tests,
  }) => PlanBlock(
    name: name ?? this.name,
    weeks: weeks == null ? this.weeks : weeks(),
    isDeload: isDeload ?? this.isDeload,
    workouts: workouts ?? this.workouts,
    tests: tests ?? this.tests,
  );
}

/// Tygodnie bloku w numeracji całego planu: od [first], razem [count].
typedef BlockWeeks = ({int first, int count});

/// Tydzień planu: jego numer i miejsce w bloku.
class PlanWeek {
  const PlanWeek({
    required this.number,
    required this.block,
    required this.blockIndex,
    required this.weekInBlock,
  });

  /// Numer w całym planie, od 1.
  final int number;
  final PlanBlock block;
  final int blockIndex;

  /// Numer w bloku, od 1.
  final int weekInBlock;

  bool get isDeload => block.isDeload;

  /// Treningi w postaci na ten tydzień.
  List<Workout> get workouts => block.workoutsIn(weekInBlock);
}
