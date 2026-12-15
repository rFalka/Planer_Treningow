import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/plan_repository.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/workout.dart';

Map<String, Object?> _planWith(Map<String, Object?> exercise) => {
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
        'weight': true,
        'perSide': true,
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
      expect(exercise.tracksWeight, isTrue);
      expect(exercise.group, 'Accessory Superset');
      expect(exercise.rampUp.toString(), '4 bar, 4 @ 70%');
      expect(exercise.rampUp?.barKg, 22.5);
      expect(exercise.notes, ['Uwaga 1', 'Uwaga 2']);
    });

    test('bez pól opcjonalnych przyjmuje wartości domyślne', () {
      final exercise = _parse({'type': 'strength', 'name': 'A', 'reps': '5'});
      expect(exercise.sets, 1);
      expect(exercise.hasRest, isFalse);
      expect(exercise.tracksWeight, isFalse);
      expect(exercise.notes, isEmpty);
    });
  });

  group('błędny plan', () {
    final invalid = <String, Map<String, Object?>>{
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
