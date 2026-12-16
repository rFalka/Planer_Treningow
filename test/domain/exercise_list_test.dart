import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/exercise_list.dart';

List<String> _describe(ExerciseList list) => [
  for (final exercise in list.exercises)
    '${exercise.name}: ${exercise.sets} × ${exercise.target}',
];

/// Tabela skopiowana przez autora: każda komórka w osobnym wierszu.
const _cells = '''
Forearm Circles
30 seconds

Banded
Shoulder
Rotation
External
10 per side
Internal
10 per side
Cuban
10 per side
Quadruped Wrist Stretch
60 seconds

Dynamic Stretching
Latissimus Dorsi
10 per side
Chest & Trapezius
30
Hollow Body Hold
 2 x 6 seconds
Scapula Push-up
10
Pushups
6''';

void main() {
  test('czyta tabelę rozgrzewki skopiowaną z PDF', () {
    final list = ExerciseList.parse('''
Main Workout Warm-up
Exercise Duration / Reps per Set
AirBike 60 seconds
Stair Climber 5 minutes
External 10 per side
Chest & Trapezius 30
Hollow Body Hold 2 x 6 seconds
Mini-band Crab Walk 1 x 10 per side
Jump Squats 2 x 4
''');
    expect(_describe(list), [
      'AirBike: 1 × 1 min',
      'Stair Climber: 1 × 5 min',
      'External: 1 × 10 powt. na stronę',
      'Chest & Trapezius: 1 × 30 powt.',
      'Hollow Body Hold: 2 × 6 s',
      'Mini-band Crab Walk: 1 × 10 powt. na stronę',
      'Jump Squats: 2 × 4 powt.',
    ]);
    expect(list.skippedLines, [
      'Main Workout Warm-up',
      'Exercise Duration / Reps per Set',
    ]);
  });

  test('czyta tabelę z osobną kolumną serii', () {
    final list = ExerciseList.parse(
      'Toe Touch Twist 1 10 per side\n'
      'Wrist Flexion 1 10 seconds per side\n'
      'Scapula Push-up 2 6',
    );
    expect(_describe(list), [
      'Toe Touch Twist: 1 × 10 powt. na stronę',
      'Wrist Flexion: 1 × 10 s na stronę',
      'Scapula Push-up: 2 × 6 powt.',
    ]);
  });

  test('czyta długości toru, dopiski i liczby w nazwie', () {
    final list = ExerciseList.parse(
      'Side Shuffle 2 lengths (one length facing each way)\n'
      'Quadruped Wrist Stretch 40s total\n'
      'Air Squat, 2s pause at the bottom 6 reps\n'
      'Wall Balls (3kg medicine ball) 2 x 6 reps',
    );
    expect(_describe(list), [
      'Side Shuffle: 1 × 2 długości (20 m)',
      'Quadruped Wrist Stretch: 1 × 40 s',
      'Air Squat, 2s pause at the bottom: 1 × 6 powt.',
      'Wall Balls (3kg medicine ball): 2 × 6 powt.',
    ]);
    expect(list.exercises.first.notes, ['one length facing each way']);
    expect(list.exercises.first, isA<DistanceExercise>());
  });

  group('tabela z komórkami w osobnych wierszach', () {
    final list = ExerciseList.parse(_cells.replaceAll('\n', '\r\n'));

    test('odczytuje się w całości', () {
      expect(_describe(list), [
        'Forearm Circles: 1 × 30 s',
        'External: 1 × 10 powt. na stronę',
        'Internal: 1 × 10 powt. na stronę',
        'Cuban: 1 × 10 powt. na stronę',
        'Quadruped Wrist Stretch: 1 × 1 min',
        'Latissimus Dorsi: 1 × 10 powt. na stronę',
        'Chest & Trapezius: 1 × 30 powt.',
        'Hollow Body Hold: 2 × 6 s',
        'Scapula Push-up: 1 × 10 powt.',
        'Pushups: 1 × 6 powt.',
      ]);
      expect(list.skippedLines, isEmpty);
    });

    test('rozpoznaje bloki i miejsce, w którym się kończą', () {
      expect(list.exercises.map((exercise) => exercise.group), [
        null,
        'Banded Shoulder Rotation',
        'Banded Shoulder Rotation',
        'Banded Shoulder Rotation',
        null,
        'Dynamic Stretching',
        'Dynamic Stretching',
        null,
        null,
        null,
      ]);
    });

    test('czyta liczbę serii w osobnej kolumnie', () {
      final withSets = ExerciseList.parse(
        'Exercise\nSets\nDuration / Reps\nper Set\n'
        'Toe Touch Twist\n1\n10 per side\n'
        'Scapula Push-up\n2\n6\n'
        'Pushups\n6\n'
        'Plank\n30\nseconds',
      );
      expect(_describe(withSets), [
        'Toe Touch Twist: 1 × 10 powt. na stronę',
        'Scapula Push-up: 2 × 6 powt.',
        'Pushups: 1 × 6 powt.',
        'Plank: 1 × 30 s',
      ]);
    });
  });

  group('blok', () {
    List<String?> groups(String text) => [
      for (final exercise in ExerciseList.parse(text).exercises) exercise.group,
    ];

    test('bierze nazwę z wiersza przed ćwiczeniem lub z dwukropkiem', () {
      expect(groups('Stretching\nExternal 10\nInternal 10'), [
        'Stretching',
        'Stretching',
      ]);
      expect(groups('Stretching:\nExternal 10'), ['Stretching']);
    });

    test('kończy się pustym wierszem albo zmianą rodzaju ćwiczenia', () {
      expect(groups('A:\nExternal 10\n\nPushups 6'), ['A', null]);
      expect(groups('A:\nExternal 10\nPlank 20 s\nPushups 6'), [
        'A',
        null,
        null,
      ]);
    });

    test('można zakończyć przed wskazanym ćwiczeniem', () {
      final list = ExerciseList.parse('A\nOne\n10\nTwo\n10\nThree\n10');
      expect(list.exercises.map((e) => e.group), ['A', 'A', 'A']);
      expect(groups(list.endBlockBefore(2)), ['A', 'A', null]);

      final none = ExerciseList.parse(list.endBlockBefore(0));
      expect(none.exercises.map((e) => e.group), [null, null, null]);
      expect(none.skippedLines, ['A']);
    });

    test('tytuł oddzielony pustym wierszem nie jest nazwą bloku', () {
      final list = ExerciseList.parse('Workout A\n\nStretching\nOne 10');
      expect(list.exercises.single.group, 'Stretching');
      expect(list.skippedLines, ['Workout A']);
    });
  });

  test('skleja wiersze złamane w środku nazwy lub dopisku', () {
    final list = ExerciseList.parse(
      'Side Shuffle 2 lengths (one\nlength facing each way)\n'
      'Air Squat, 2s pause at the\nbottom 6 reps',
    );
    expect(_describe(list), [
      'Side Shuffle: 1 × 2 długości (20 m)',
      'Air Squat, 2s pause at the bottom: 1 × 6 powt.',
    ]);
    expect(list.exercises.first.notes, ['one length facing each way']);
  });

  test('zakresy: powtórzenia w całości, czas do górnej granicy', () {
    final list = ExerciseList.parse('Dips 8-10\nPlank 20-30 s');
    expect(_describe(list), ['Dips: 1 × 8–10 powt.', 'Plank: 1 × 30 s']);
  });

  test('wiersze, z których nie da się zrobić ćwiczenia, są pomijane', () {
    final list = ExerciseList.parse('30 seconds\nDips 10-8\nPushups 0');
    expect(list.exercises, isEmpty);
    expect(list.skippedLines, ['30 seconds', 'Dips 10-8', 'Pushups 0']);
  });

  test('czyta wiersz sklejony z dwóch wierszy z Windows', () {
    // Po usunięciu \n klawiszem Backspace w środku zostaje niewidoczny \r.
    final list = ExerciseList.parse(
      'External\rBanded Shoulder Rotation 10 per side\r\n'
      'Latissimus Dorsi \rDynamic Stretching 10 per side\r\n'
      'Chest & Trapezius\rDynamic Stretching 30',
    );
    expect(_describe(list), [
      'External Banded Shoulder Rotation: 1 × 10 powt. na stronę',
      'Latissimus Dorsi Dynamic Stretching: 1 × 10 powt. na stronę',
      'Chest & Trapezius Dynamic Stretching: 1 × 30 powt.',
    ]);
    expect(list.skippedLines, isEmpty);
  });

  test('pusty tekst daje pustą listę', () {
    final list = ExerciseList.parse(' \n');
    expect(list.exercises, isEmpty);
    expect(list.skippedLines, isEmpty);
  });
}
