import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/completed_workout.dart';

import '../client_results.dart';
import '../endurance.dart';
import '../heart_rate.dart';

final _start = DateTime(2026, 12, 21, 18);

DateTime _at(int minutes) => _start.add(Duration(minutes: minutes));

void main() {
  /// Trening z dwoma protokołami: 18:00–18:10 i 18:30–18:50.
  final workout = CompletedWorkout(
    workoutName: 'Bieganie',
    startedAt: _start,
    finishedAt: _at(60),
    logs: [
      for (final (name, minute, length) in [('Bieg', 0, 10), ('Rower', 30, 20)])
        ...enduranceWorkout(
          endurance('$length min', name: name, warmUp: '', coolDown: ''),
          _at(minute),
        ).logs,
    ],
  );

  test('z całego zapisu zostaje czas protokołów z małym zapasem', () {
    final track = trackOf(_at(-30), [(3 * 3600, 120)]);
    final part = workout.heartRateFrom(track)!;
    expect(part.start, _at(-1));
    expect(part.end, _at(53));
    expect(part.addedAt, track.addedAt);
    // Krótszy zapis zostaje cały.
    final short = trackOf(_at(5), [(600, 120)]);
    expect(workout.heartRateFrom(short), short);
  });

  test('plik z innej pory nie pasuje do treningu', () {
    expect(workout.heartRateFrom(trackOf(_at(50), [(600, 120)])), isNull);
    expect(workout.heartRateFrom(trackOf(_at(-10), [(600, 120)])), isNull);
    expect(workout.heartRateFrom(trackOf(_at(49), [(600, 120)])), isNotNull);
    final strength = workoutFrom(receivedPlan(), 'A', _start);
    expect(strength.heartRateFrom(trackOf(_start, [(600, 120)])), isNull);
  });

  test('tętno można dołączyć i usunąć, a reszta się nie zmienia', () {
    final track = trackOf(_start, [(600, 120)]);
    final measured = workout.withHeartRate(track);
    expect(measured.heartRate, track);
    expect(measured.logs, workout.logs);
    expect(measured.withComment('Dobrze').heartRate, track);
    expect(measured.withoutBodyWeight().heartRate, track);
    expect(measured.withHeartRate(null).heartRate, isNull);
  });
}
