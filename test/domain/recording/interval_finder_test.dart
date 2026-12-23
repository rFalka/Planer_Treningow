import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/interval_finder.dart';
import 'package:planer_treningow/domain/recording/recording.dart';
import 'package:planer_treningow/domain/time_range.dart';

import '../../recordings.dart';

const _warmUp = (600, 0.5);
const _coolDown = (420, 0.4);

/// Kiedy powinny być interwały, gdy przed nimi jest rozgrzewka.
List<(int, int)> _planned(List<Effort> efforts) {
  var second = _warmUp.$1;
  return [
    for (final (index, (seconds, _)) in efforts.indexed)
      () {
        final range = (second, second += seconds);
        return index.isEven ? range : null;
      }(),
  ].nonNulls.toList();
}

/// Sprawdza, czy każda granica wypadła najwyżej o [within] sekund od planu.
void _expectClose(
  List<TimeRange> found,
  List<(int, int)> planned, {
  required int within,
}) {
  expect(found, hasLength(planned.length), reason: '${secondsOf(found)}');
  for (final (index, (from, to)) in secondsOf(found).indexed) {
    final (start, end) = planned[index];
    expect(from, closeTo(start, within), reason: 'początek ${index + 1}');
    expect(to, closeTo(end, within), reason: 'koniec ${index + 1}');
  }
}

void main() {
  final sessions = {
    '6 × 3 min': intervalsOf(6, 180, rest: 180),
    '4 × 4 min z krótszą przerwą': intervalsOf(4, 240, rest: 180, easy: 0.45),
    '10 × 400 m': intervalsOf(10, 85, rest: 90, load: 1, easy: 0.2),
    '3 × 10 min z minutą przerwy': intervalsOf(3, 600, rest: 60, load: 0.8),
    '20 × 30 s': intervalsOf(20, 30, rest: 30, load: 1, easy: 0.4),
    'piramida': const [
      (60, 1.0),
      (90, 0.35),
      (120, 0.95),
      (90, 0.35),
      (180, 0.9),
      (90, 0.35),
      (240, 0.87),
      (90, 0.35),
      (180, 0.9),
      (90, 0.35),
      (120, 0.95),
      (90, 0.35),
      (60, 1.0),
    ],
  };

  group('tempo i tętno razem', () {
    for (final MapEntry(key: name, value: efforts) in sessions.entries) {
      test(name, () {
        final recording = recordingOf([_warmUp, ...efforts, _coolDown]);
        _expectClose(findIntervals(recording), _planned(efforts), within: 3);
      });
    }
  });

  group('samo tętno', () {
    for (final name in [
      '6 × 3 min',
      '4 × 4 min z krótszą przerwą',
      '3 × 10 min z minutą przerwy',
    ]) {
      test(name, () {
        final efforts = sessions[name]!;
        final recording = recordingOf(
          [_warmUp, ...efforts, _coolDown],
          channels: const {Channel.heartRate},
        );
        _expectClose(findIntervals(recording), _planned(efforts), within: 20);
      });
    }

    test('nie pokaże interwałów krótszych niż reakcja serca', () {
      final recording = recordingOf(
        [_warmUp, ...sessions['20 × 30 s']!, _coolDown],
        channels: const {Channel.heartRate},
      );
      expect(findIntervals(recording), isEmpty);
    });
  });

  group('jeden kanał', () {
    final efforts = sessions['6 × 3 min']!;
    final recording = recordingOf(
      [_warmUp, ...efforts, _coolDown],
      activity: Activity.cycling,
      channels: const {Channel.power, Channel.heartRate},
    );

    test('moc', () {
      _expectClose(
        findIntervals(recording, by: Channel.power),
        _planned(efforts),
        within: 3,
      );
    });

    test('kanał, którego nie ma w pliku', () {
      expect(findIntervals(recording, by: Channel.speed), isEmpty);
    });
  });

  test('serie krótkich odcinków to osobne interwały, a nie jedna seria', () {
    final efforts = [
      for (var set = 0; set < 3; set++) ...[
        if (set > 0) (180, 0.35),
        ...intervalsOf(8, 30, rest: 30, load: 1, easy: 0.4),
      ],
    ];
    final recording = recordingOf(
      [_warmUp, ...efforts, _coolDown],
      channels: const {Channel.speed},
    );
    expect(findIntervals(recording), hasLength(24));
  });

  test('przerwa ze stojącym zegarkiem nadal jest przerwą', () {
    // Ktoś zatrzymuje zegarek na czas odpoczynku i tętno w tym czasie spada.
    final whole = recordingOf([
      _warmUp,
      ...intervalsOf(4, 240, rest: 180, easy: 0.1),
      _coolDown,
    ]);
    bool isPaused(int second) => [
      (840, 1020),
      (1260, 1440),
      (1680, 1860),
    ].any((pause) => second >= pause.$1 + 5 && second < pause.$2 - 5);
    final recording = Recording(
      activity: whole.activity,
      start: whole.start,
      channels: {
        for (final channel in [Channel.heartRate, Channel.speed])
          channel: [
            for (final (second, value) in whole.valuesOf(channel).indexed)
              isPaused(second) ? Recording.missing : value,
          ],
      },
    );
    expect(findIntervals(recording), hasLength(4));
  });

  group('treningi bez interwałów', () {
    test('dwie długie połowy z odpoczynkiem', () {
      final recording = recordingOf(const [
        (300, 0.4),
        (2700, 0.8),
        (600, 0.2),
        (2700, 0.8),
      ]);
      expect(findIntervals(recording), isEmpty);
    });

    test('wycieczka z długim postojem', () {
      final recording = recordingOf(const [
        (1500, 0.7),
        (180, 0.1),
        (1400, 0.7),
        (1700, 0.1),
        (1300, 0.7),
        (240, 0.1),
        (1200, 0.7),
      ], activity: Activity.cycling);
      expect(findIntervals(recording), isEmpty);
    });

    test('dwa mocne odcinki różnej długości', () {
      final recording = recordingOf(const [(420, 0.9), (390, 0.6), (240, 0.9)]);
      expect(findIntervals(recording), isEmpty);
    });

    test('niepewny wynik z samego tempa albo samego tętna', () {
      final recording = recordingOf(const [
        (330, 0.9),
        (240, 0.7),
        (120, 0.8),
        (390, 0.8),
      ]);
      expect(findIntervals(recording), isEmpty);
    });

    test('równy bieg', () {
      final recording = recordingOf(const [(300, 0.5), (3000, 0.62)]);
      expect(findIntervals(recording), isEmpty);
    });

    test('bieg z postojami na światłach', () {
      final recording = recordingOf(const [
        (420, 0.65),
        (25, 0),
        (900, 0.65),
        (40, 0),
        (180, 0.65),
        (15, 0),
        (1300, 0.65),
        (50, 0),
        (260, 0.65),
      ]);
      expect(findIntervals(recording), isEmpty);
    });

    test('pusty kanał nie wywraca szukania', () {
      final recording = recordingOf(const [(30, 0.5)]);
      expect(findIntervals(recording), isEmpty);
      expect(findMainEffort(recording), isNull);
    });
  });

  group('najmocniejszy ciągły wysiłek', () {
    test('tempo między rozgrzewką i rozchodzeniem', () {
      final recording = recordingOf(const [
        (900, 0.5),
        (1200, 0.85),
        (600, 0.4),
      ]);
      expect(findIntervals(recording), isEmpty);
      final effort = findMainEffort(recording)!;
      expect(effort.from.inSeconds, closeTo(900, 5));
      expect(effort.to.inSeconds, closeTo(2100, 5));
    });

    test('w równym treningu go nie ma', () {
      final recording = recordingOf(const [(3000, 0.62)]);
      expect(findMainEffort(recording), isNull);
    });
  });
}
