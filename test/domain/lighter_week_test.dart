import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/lighter_week.dart';
import 'package:planer_treningow/domain/workout.dart';

StrengthExercise _strength(
  String name, {
  int sets = 4,
  List<int> reserve = const [2],
  Set<int> amrap = const {},
  bool isolation = false,
  String? group,
}) => StrengthExercise(
  name: name,
  reps: IntRange(6, 8),
  sets: sets,
  reserveTargets: reserve,
  amrapSets: amrap,
  isIsolation: isolation,
  tracksWeight: true,
  group: group,
);

void main() {
  test('serie mniej więcej o połowę, ale nie mniej niż 2', () {
    expect([1, 2, 3, 4, 5, 6].map(LighterWeek.setsFor), [1, 2, 2, 2, 3, 3]);
  });

  test('RIR: pierwsza wartość i ostatnie, każda o 2 wyżej', () {
    List<int> lighter(List<int> targets, int sets) => LighterWeek.lighten(
      StrengthExercise(
        name: 'Squat',
        reps: IntRange(5, 8),
        sets: sets,
        reserveTargets: targets,
      ),
    ).reserveTargets;
    expect(lighter([2, 2, 2, 1, 1], 5), [4, 3, 3]);
    expect(lighter([2, 2, 1, 1], 4), [4, 3]);
    expect(lighter([1, 1, 0], 3), [3, 2]);
    expect(lighter([2], 3), [4]);
    expect(lighter([], 3), isEmpty);
  });

  test('ćwiczenie traci serie do upadku, a powtórzenia zostają', () {
    final lighter = LighterWeek.lighten(
      _strength(
        'Bench Press',
        sets: 3,
        reserve: const [2, 1, 0],
        amrap: const {2},
      ),
    ) as StrengthExercise;

    expect(lighter.sets, 2);
    expect(lighter.reserveTargets, [4, 2]);
    expect(lighter.hasAmrap, isFalse);
    expect(lighter.reps, IntRange(6, 8));
  });

  test('ćwiczenie na czas ma mniej serii i ten sam SIR', () {
    final plank = TimedExercise(
      name: 'Plank',
      duration: const Duration(seconds: 40),
      sets: 4,
      reserveTargets: const [5],
    );
    final lighter = LighterWeek.lighten(plank);

    expect(lighter.sets, 2);
    expect(lighter.reserveTargets, [5]);
  });

  test('trening pomija izolacje, a rozgrzewka zostaje', () {
    final workout = Workout(
      name: 'Pull 1',
      warmUp: [
        TimedExercise(name: 'Rower', duration: const Duration(minutes: 5)),
      ],
      mainExercises: [
        _strength('Pull-up', sets: 5, reserve: const [2, 2, 2, 1, 1]),
        _strength('Biceps Curl', sets: 3, isolation: true),
      ],
    );

    final lighter = LighterWeek.apply(workout);

    expect(lighter.name, 'Pull 1 · lżejszy tydzień');
    expect(lighter.exercisesIn(WorkoutPhase.warmUp).single.name, 'Rower');
    final main = lighter.exercisesIn(WorkoutPhase.main);
    expect(main.map((exercise) => exercise.name), ['Pull-up']);
    expect(main.single.sets, 3);
    expect(main.single.reserveTargets, [4, 3, 3]);
  });

  test('same izolacje zostają, żeby było co trenować', () {
    final workout = Workout(
      name: 'Ramiona',
      mainExercises: [
        _strength('Biceps Curl', isolation: true),
        _strength('Triceps Pushdown', isolation: true),
      ],
    );

    final main = LighterWeek.apply(workout).exercisesIn(WorkoutPhase.main);

    expect(main, hasLength(2));
    expect(main.every((exercise) => exercise.sets == 2), isTrue);
  });

  test('superseria zostaje superserią', () {
    final workout = Workout(
      name: 'Push',
      mainExercises: [
        _strength('Dip', group: 'A'),
        _strength('Push-up', group: 'A'),
      ],
    );

    final main = LighterWeek.apply(workout).exercisesIn(WorkoutPhase.main);

    expect(main.map((exercise) => exercise.group), ['A', 'A']);
  });
}
