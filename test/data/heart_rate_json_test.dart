import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/heart_rate_json.dart';
import 'package:planer_treningow/data/history_repository.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/heart_rate_track.dart';

import '../endurance.dart';
import '../heart_rate.dart';

final _start = DateTime(2026, 12, 21, 18);

CompletedWorkout _workout(HeartRateTrack? track) => enduranceWorkout(
  endurance('4 × 4 min, 3 min'),
  _start,
).withHeartRate(track);

Map<String, dynamic> _json(CompletedWorkout workout) =>
    jsonDecode(jsonEncode(completedWorkoutToJson(workout)))
        as Map<String, dynamic>;

void main() {
  group('tętno jako tekst', () {
    test('litera mówi, o ile zmieniło się tętno', () {
      expect(encodeBeats([95, 95, 96, 94, 94]), '[95]mnkm');
      expect(encodeBeats([95, 107, 95]), '[95]ya');
      expect(encodeBeats([95, 108]), '[95][108]');
      expect(encodeBeats([95, 0, 0, 95]), '[95]__[95]');
    });

    test('odczyt odtwarza każdą sekundę', () {
      final beats = [
        for (var second = 0; second < 500; second++)
          second % 97 == 0 ? 0 : 60 + (second * 37 % 101),
      ];
      expect(decodeBeats(encodeBeats(beats)), beats);
      expect(decodeBeats(''), isEmpty);
    });

    test('uszkodzony tekst nie daje przypadkowych liczb', () {
      for (final text in [
        'm',
        '_m',
        '[95]z',
        '[95]M',
        '[95]5',
        '[1234]',
        '[',
      ]) {
        expect(
          () => decodeBeats(text),
          throwsA(isA<StorageException>()),
          reason: text,
        );
      }
    });
  });

  test('tętno zapisuje się z treningiem', () {
    final track = trackOf(_start, [(60, 100), (20, 0), (60, 150)]);
    final read = completedWorkoutFromJson(_json(_workout(track)));
    expect(read.heartRate, track);
    expect(read.heartRate!.start.isUtc, isFalse);
    expect(_json(_workout(null)), isNot(contains('heartRate')));
    expect(completedWorkoutFromJson(_json(_workout(null))).heartRate, isNull);
  });

  test('uszkodzone tętno nie zabiera wyników treningu', () {
    final track = trackOf(_start, [(60, 100)]);
    for (final (key, value) in [
      ('beats', '[95]?'),
      ('beats', '___'),
      ('beats', '[999]'),
      ('beats', 5),
      ('start', 'wczoraj'),
      ('addedAt', null),
    ]) {
      final json = _json(_workout(track));
      (json['heartRate'] as Map<String, dynamic>)[key] = value;
      final read = completedWorkoutFromJson(json);
      expect(read.heartRate, isNull, reason: '$key: $value');
      expect(read.endurance, hasLength(1));
    }
  });
}
