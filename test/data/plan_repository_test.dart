import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/json_file_store.dart';
import 'package:planer_treningow/data/plan_json.dart';
import 'package:planer_treningow/data/plan_repository.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/plan_block.dart';
import 'package:planer_treningow/domain/plan_schedule.dart';
import 'package:planer_treningow/domain/set_result.dart';
import 'package:planer_treningow/domain/strength_test.dart';
import 'package:planer_treningow/domain/training_week.dart';
import 'package:planer_treningow/domain/week_change.dart';
import 'package:planer_treningow/domain/weekday.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/training_plan.dart';

Map<String, Object?> _planWith(Map<String, Object?> exercise) => {
  'id': 'plan',
  'name': 'Plan',
  'workouts': [
    {
      'name': 'A',
      'main': [exercise],
    },
  ],
};

Exercise _parse(Map<String, Object?> exercise) =>
    planFromJson(_planWith(exercise)).workouts.single.steps.single.exercise;

/// Zasoby trzymane w pamięci, żeby sprawdzić uszkodzone pliki.
class _MemoryBundle extends CachingAssetBundle {
  _MemoryBundle(this._files);

  final Map<String, String> _files;

  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(utf8.encode(_files[key]!));
}

void main() {
  group('dzień treningu', () {
    Workout read(Map<String, Object?> workout) => planFromJson({
      'id': 'plan',
      'name': 'Plan',
      'workouts': [workout],
    }).workouts.single;

    test('zapisuje się w planie, także gdy go nie ma', () {
      for (final day in [Weekday.friday, null]) {
        final json = workoutToJson(
          Workout(name: 'A', description: 'Środa', day: day),
        );
        final saved = read(
          jsonDecode(jsonEncode(json)) as Map<String, Object?>,
        );
        expect(saved.day, day);
        expect(saved.description, 'Środa');
      }
    });

    test('w planie sprzed 0.3.3 przechodzi z opisu albo nazwy', () {
      final described = read({'name': 'OHP', 'description': 'poniedziałek'});
      expect(described.day, Weekday.monday);
      expect(described.description, isEmpty);
      expect(read({'name': 'Friday'}).day, Weekday.friday);
      final other = read({'name': 'Piątek', 'description': 'Nogi, środa'});
      expect(other.day, Weekday.friday);
      expect(other.description, 'Nogi, środa');
      expect(read({'name': 'A', 'description': 'Nogi'}).day, isNull);
    });

    test('nieznany dzień to brak dnia', () {
      expect(read({'name': 'Piątek', 'day': 'ósmy'}).day, isNull);
    });
  });

  group('odczyt ćwiczeń', () {
    test('tworzy klasę odpowiednią do typu', () {
      expect(
        _parse({'type': 'strength', 'name': 'Squat', 'reps': '6-8'}),
        isA<StrengthExercise>(),
      );
      expect(
        _parse({'type': 'timed', 'name': 'Plank', 'seconds': 20}),
        isA<TimedExercise>(),
      );
      expect(
        _parse({
          'type': 'distance',
          'name': 'Carry',
          'lengths': '2-3',
          'lengthMeters': 10,
        }),
        isA<DistanceExercise>(),
      );
    });

    test('przenosi wszystkie parametry', () {
      final exercise = _parse({
        'type': 'strength',
        'name': 'Lateral Step-up',
        'sets': 2,
        'reps': '8-10',
        'tempo': '30x1',
        'reserve': [3, 2],
        'restSeconds': 60,
        'sideRestSeconds': 30,
        'weight': true,
        'weightStepKg': 1.25,
        'bodyweight': true,
        'perSide': true,
        'startSide': 'left',
        'group': 'Accessory Superset',
        'rampUp': '4 bar, 4 @ 70%',
        'barKg': 22.5,
        'notes': ['Uwaga 1', 'Uwaga 2'],
      });
      expect(exercise.target, '8–10 powt. na stronę');
      expect(exercise.pace, '30x1');
      expect(exercise.sets, 2);
      expect(exercise.reserveTargets, [3, 2]);
      expect(exercise.rest, const Duration(minutes: 1));
      expect(exercise.sideRest, const Duration(seconds: 30));
      expect(exercise.startSide, Side.left);
      expect(exercise.tracksWeight, isTrue);
      expect(exercise.weightStepKg, 1.25);
      expect(exercise.usesBodyweight, isTrue);
      expect(exercise.group, 'Accessory Superset');
      expect(exercise.rampUp.toString(), '4 bar, 4 @ 70%');
      expect(exercise.rampUp?.barKg, 22.5);
      expect(exercise.notes, ['Uwaga 1', 'Uwaga 2']);
    });

    test('wyłączony asystent planu zapisuje się i wczytuje', () {
      final plan = planFromJson(
        _planWith({'type': 'strength', 'name': 'A', 'reps': '5'}),
      );
      final off = plan.copyWith(assistantEnabled: false);

      expect(plan.assistantEnabled, isTrue);
      expect(planToJson(plan).containsKey('assistant'), isFalse);
      expect(planToJson(off)['assistant'], isFalse);
      expect(planFromJson(planToJson(off)).assistantEnabled, isFalse);
      expect(off.ownCopy(id: 'kopia', name: 'Kopia').assistantEnabled, isFalse);
    });

    test('tryb progresji zapisuje się tylko, gdy nie jest automatyczny', () {
      final chosen = _parse({
        'type': 'strength',
        'name': 'A',
        'reps': '5',
        'progression': 'loadToReserve',
      });
      final unknown = _parse({
        'type': 'strength',
        'name': 'A',
        'reps': '5',
        'progression': 'zNowszejWersji',
      });

      expect(
        (chosen as StrengthExercise).progression,
        ProgressionMode.loadToReserve,
      );
      expect(exerciseToJson(chosen)['progression'], 'loadToReserve');
      expect((unknown as StrengthExercise).progression, ProgressionMode.auto);
      expect(exerciseToJson(unknown).containsKey('progression'), isFalse);
    });

    test('AMRAP i izolacja zapisują się osobnymi polami', () {
      final exercise = StrengthExercise(
        name: 'Bench Press',
        reps: IntRange.exactly(5),
        sets: 3,
        reserveTargets: const [2, 2, 0],
        amrapSets: const {2},
        isIsolation: true,
      );
      final json = exerciseToJson(exercise);

      // Starsza wersja przeczyta samo „reserve”: 2-2-0.
      expect(json['reserve'], [2, 2, 0]);
      expect(json['amrap'], [2]);
      expect(json['isolation'], isTrue);
      final restored = _parse(json);
      expect(restored.reserveText, '2-2-A');
      expect(restored.isIsolation, isTrue);

      final plain = exerciseToJson(
        StrengthExercise(name: 'A', reps: IntRange.exactly(5)),
      );
      expect(plain.containsKey('amrap'), isFalse);
      expect(plain.containsKey('isolation'), isFalse);
    });

    test('bez pól opcjonalnych przyjmuje wartości domyślne', () {
      final exercise = _parse({'type': 'strength', 'name': 'A', 'reps': '5'});
      expect(exercise.sets, 1);
      expect(exercise.hasRest, isFalse);
      expect(exercise.tracksWeight, isFalse);
      expect(exercise.weightStepKg, Exercise.defaultWeightStepKg);
      expect(exercise.usesBodyweight, isFalse);
      expect(exercise.notes, isEmpty);
    });
  });

  group('tygodnie planu', () {
    final plan = TrainingPlan(
      id: 'plan',
      name: 'Plan',
      schedule: PlanSchedule(
        start: TrainingWeek.of(DateTime(2026, 12, 7)),
        repeated: [TrainingWeek.of(DateTime(2026, 12, 14))],
        passed: [TrainingWeek.of(DateTime(2026, 12, 28))],
      ),
      blocks: [
        PlanBlock(
          name: 'Akumulacja',
          weeks: 4,
          workouts: [
            Workout(
              name: 'A',
              mainExercises: [
                StrengthExercise(
                  name: 'Press',
                  reps: IntRange(8, 10),
                  sets: 2,
                  changes: [
                    WeekChange(
                      fromWeek: 2,
                      sets: 3,
                      range: IntRange(4, 6),
                      reserveTargets: const [2, 1, 0],
                      amrapSets: const {2},
                    ),
                  ],
                ),
                TimedExercise(
                  name: 'Plank',
                  duration: const Duration(seconds: 20),
                  reserveTargets: const [2],
                  changes: [
                    WeekChange(
                      fromWeek: 3,
                      duration: const Duration(seconds: 30),
                      reserveTargets: const [],
                    ),
                  ],
                ),
              ],
            ),
          ],
          tests: [
            BlockTest(
              week: 4,
              day: Weekday.friday,
              taper: TaperMode.own,
              exercises: [
                TestedExercise(name: 'Press', kind: TestKind.repMax, reps: 3),
              ],
            ),
          ],
        ),
        PlanBlock(weeks: 1, isDeload: true),
      ],
    );

    test('bloki, zmiany, testy i początek planu przechodzą przez zapis', () {
      final json = jsonDecode(jsonEncode(planToJson(plan)));
      final restored = planFromJson(json);
      expect(json.containsKey('workouts'), isFalse);
      expect(restored.schedule, plan.schedule);
      final [block, deload] = restored.blocks;
      expect(
        (block.name, block.weeks, block.isDeload),
        ('Akumulacja', 4, false),
      );
      expect((deload.name, deload.weeks, deload.isDeload), ('', 1, true));
      final [press, plank] = block.workouts.single.exercisesIn(
        WorkoutPhase.main,
      );
      expect(press.changes.single.fromWeek, 2);
      final changed = press.inWeek(2);
      expect(
        (changed.sets, changed.goal, changed.reserveText),
        (3, '4–6 powt.', '2-1-A'),
      );
      // Zmiana na „bez RIR” to nie to samo co brak zmiany.
      expect(plank.inWeek(2).reserveText, '2');
      expect(plank.inWeek(3).reserveText, isEmpty);
      expect(plank.inWeek(3).goal, '30 s');
      final test = block.tests.single;
      expect(
        (test.week, test.day, test.taper),
        (4, Weekday.friday, TaperMode.own),
      );
      expect(test.exercises.single.label, '3RM');
    });

    test('plan bez tygodni zapisuje się jak przed 0.3.4', () {
      final json = planToJson(
        TrainingPlan(
          id: 'a',
          name: 'A',
          workouts: [Workout(name: 'A')],
        ),
      );
      expect(json.keys, ['id', 'name', 'workouts']);
      expect(planFromJson(json).hasWeeks, isFalse);
    });

    test('zła data początku to uszkodzony plik', () {
      final json = planToJson(plan);
      json['schedule'] = {'start': 'wczoraj'};
      expect(() => planFromJson(json), throwsA(isA<StorageException>()));
    });
  });

  group('daty testu', () {
    final plan = TrainingPlan(
      id: 'plan',
      name: 'Plan',
      fixedTests: [
        TestDay(
          date: DateTime(2027, 2, 15),
          taper: TaperMode.days14,
          exercises: [
            TestedExercise(name: 'Squat', kind: TestKind.repMax, reps: 3),
            TestedExercise(
              name: 'Bench',
              kind: TestKind.amrap,
              load: const TestLoad.percent(75),
            ),
            TestedExercise(
              name: 'Dip',
              kind: TestKind.amrap,
              load: const TestLoad.kilograms(20),
            ),
          ],
        ),
      ],
    );

    test('zapisują się z rodzajem testu i taperem', () {
      final json = jsonDecode(jsonEncode(planToJson(plan)));
      final restored = planFromJson(json).tests.single;

      expect(json['tests'][0]['date'], '2027-02-15');
      expect(restored.date, DateTime(2027, 2, 15));
      expect(restored.taper, TaperMode.days14);
      expect(restored.exercises.map((exercise) => exercise.label), [
        '3RM',
        'AMRAP 75% 1RM',
        'AMRAP 20 kg',
      ]);
      expect(
        planToJson(TrainingPlan(id: 'a', name: 'A')).containsKey('tests'),
        isFalse,
      );
    });

    test('nieznany rodzaj testu się pomija, a nieznany taper to własny', () {
      final json = planToJson(plan);
      final tests = json['tests']! as List<Object?>;
      final test = tests.single! as Map<String, Object?>;
      test['taper'] = 'zNowszejWersji';
      final exercises = test['exercises']! as List<Object?>;
      (exercises.first! as Map<String, Object?>)['kind'] = 'zNowszejWersji';

      final restored = planFromJson(json).tests.single;

      expect(restored.taper, TaperMode.own);
      expect(restored.exercises, hasLength(2));
    });
  });

  group('błędny plan', () {
    final invalid = <String, Map<String, Object?>>{
      'nieznana strona': {
        'type': 'strength',
        'name': 'A',
        'reps': '5',
        'perSide': true,
        'startSide': 'środek',
      },
      'nieznany typ': {'type': 'yoga', 'name': 'A'},
      'brak nazwy': {'type': 'strength', 'reps': '5'},
      'brak powtórzeń': {'type': 'strength', 'name': 'A'},
      'liczba zamiast tekstu': {'type': 'strength', 'name': 'A', 'reps': 5},
      'tekst na liście RIR': {
        'type': 'strength',
        'name': 'A',
        'reps': '5',
        'reserve': ['2'],
      },
      'błędne tempo': {
        'type': 'strength',
        'name': 'A',
        'reps': '5',
        'tempo': '20',
      },
    };
    invalid.forEach((name, exercise) {
      test(name, () {
        expect(() => _parse(exercise), throwsA(isA<AppException>()));
      });
    });

    test('JSON, który nie jest obiektem', () {
      expect(() => planFromJson([1, 2]), throwsA(isA<StorageException>()));
    });

    test('repozytorium podaje, który plik jest uszkodzony', () {
      for (final content in ['{', '{"name": "Plan"}']) {
        final repository = AssetPlanRepository(
          _MemoryBundle({'plan.json': content}),
          paths: const ['plan.json'],
        );
        expect(
          repository.loadAll,
          throwsA(
            isA<StorageException>().having(
              (error) => error.message,
              'message',
              contains('plan.json'),
            ),
          ),
        );
      }
    });
  });

  group('własne plany', () {
    late EditablePlanRepository repository;
    late Directory directory;

    setUp(() {
      directory = Directory.systemTemp.createTempSync('plany_');
      addTearDown(() => directory.deleteSync(recursive: true));
      repository = StoredPlanRepository(JsonFileStore(() async => directory));
    });

    test('zapisany plan odczytuje się bez żadnej zmiany', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      // Wbudowane plany mają wszystkie rodzaje ćwiczeń i parametrów.
      for (final plan in await AssetPlanRepository(rootBundle).loadAll()) {
        await repository.save(plan);
        final loaded = (await repository.loadAll()).single;
        expect(planToJson(loaded), planToJson(plan));
        await repository.delete(plan);
      }
    });

    test('plan w budowie też da się zapisać', () async {
      await repository.save(
        TrainingPlan(
          id: 'a',
          name: 'Plan',
          workouts: [Workout(name: 'A')],
        ),
      );
      final loaded = (await repository.loadAll()).single;
      expect(loaded.workouts.single.canStart, isFalse);
    });

    test('ponowny zapis zastępuje plan zamiast dodawać drugi', () async {
      final plan = TrainingPlan(id: 'a', name: 'Plan');
      await repository.save(plan);
      await repository.save(plan.copyWith(name: 'Nowa nazwa'));
      expect((await repository.loadAll()).single.name, 'Nowa nazwa');
    });

    test('plany są ułożone według nazwy', () async {
      for (final (id, name) in [('1', 'b'), ('2', 'C'), ('3', 'A')]) {
        await repository.save(TrainingPlan(id: id, name: name));
      }
      final names = (await repository.loadAll()).map((plan) => plan.name);
      expect(names, ['A', 'b', 'C']);
    });

    test('uszkodzony plan nie blokuje pozostałych i da się usunąć', () async {
      await repository.save(TrainingPlan(id: '1', name: 'A'));
      File('${directory.path}/2.json').writeAsStringSync('{"id":"2","name":');
      expect((await repository.loadAll()).single.name, 'A');

      final damaged = (await repository.loadDamaged()).single;
      expect(damaged.name, '2');
      await repository.deleteDamaged(damaged);
      expect(await repository.loadDamaged(), isEmpty);
      expect(await repository.loadAll(), hasLength(1));
    });

    test('usunięcie dotyczy jednego planu i można je powtórzyć', () async {
      final first = TrainingPlan(id: '1', name: 'A');
      await repository.save(first);
      await repository.save(TrainingPlan(id: '2', name: 'B'));
      await repository.delete(first);
      await repository.delete(first);
      expect((await repository.loadAll()).single.name, 'B');
    });
  });

  group('wbudowane plany', () {
    late List<TrainingPlan> plans;

    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      plans = await AssetPlanRepository(rootBundle).loadAll();
    });

    Workout workout(String name) => plans
        .expand((plan) => plan.workouts)
        .singleWhere((workout) => workout.name == name);

    test('wczytują się wszystkie', () {
      expect(plans.map((plan) => plan.name), [
        'OHP + podciąganie',
        'Siła ogólna 2× w tygodniu',
      ]);
    });

    test('OHP Heavy ma parametry z planu w PDF', () {
      final ohp = workout('OHP Heavy + Main');
      final press = ohp.exercisesIn(WorkoutPhase.main).first;
      expect(press.target, '4 powt.');
      expect(press.sets, 5);
      expect(press.reserveTargets, [2, 2, 2, 1, 1]);
      expect(press.rest, const Duration(minutes: 6));
      expect(press.rampUp?.weightsFor(60), [20, 35, 47.5]);
      expect(ohp.exercisesIn(WorkoutPhase.warmUp), hasLength(14));
    });

    test('Workout A zawiera wszystkie trzy rodzaje ćwiczeń', () {
      final exercises = workout('Workout A').steps.map((s) => s.exercise);
      expect(exercises.whereType<StrengthExercise>(), isNotEmpty);
      expect(exercises.whereType<TimedExercise>(), isNotEmpty);
      expect(exercises.whereType<DistanceExercise>(), isNotEmpty);
      expect(workout('Workout A').workingSets, 17);
    });
  });
}
