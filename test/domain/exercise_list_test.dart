import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/exercise_list.dart';

List<String> _describe(ExerciseList list) => [
  for (final exercise in list.exercises)
    '${exercise.name}: ${exercise.sets} × ${exercise.target}',
];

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

  test('wiersz z dwukropkiem nazywa blok aż do pustego wiersza', () {
    final list = ExerciseList.parse(
      'Banded Shoulder Rotation:\n'
      'External 10 per side\n'
      'Internal 10 per side\n'
      '\n'
      'Pushups 6',
    );
    expect(list.exercises.map((exercise) => exercise.group), [
      'Banded Shoulder Rotation',
      'Banded Shoulder Rotation',
      null,
    ]);
    expect(list.skippedLines, isEmpty);
  });

  test('zakresy: powtórzenia w całości, czas do górnej granicy', () {
    final list = ExerciseList.parse('Dips 8-10\nPlank 20-30 s');
    expect(_describe(list), ['Dips: 1 × 8–10 powt.', 'Plank: 1 × 30 s']);
  });

  test('wiersze bez ćwiczenia trafiają do pominiętych', () {
    final list = ExerciseList.parse(
      'Pushups\n30 seconds\nPushups 0\nDips 10-8',
    );
    expect(list.exercises, isEmpty);
    expect(list.skippedLines, [
      'Pushups',
      '30 seconds',
      'Pushups 0',
      'Dips 10-8',
    ]);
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
