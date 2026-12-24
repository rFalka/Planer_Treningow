import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/endurance_protocol.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/protocol_notation.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/protocol_fitting.dart';
import 'package:planer_treningow/domain/recording/recording.dart';

import '../../recordings.dart';

EnduranceProtocol _protocol(String text) =>
    EnduranceProtocol(main: parseProtocolParts(text, isMain: true));

/// Odcinki wysiłku z dopasowanego protokołu, w sekundach.
List<(int, int)> _workOf(Recording recording, String text) {
  final placed = placeProtocol(recording, _protocol(text));
  return secondsOf(placed.rangesOf(StepRole.work));
}

void main() {
  test('każdy odcinek rozgrzewki ma osobne miejsce', () {
    final placed = placeProtocol(
      recordingOf([
        (240, 0.3),
        (180, 0.4),
        ...intervalsOf(4, 240, rest: 180),
        (300, 0.3),
      ]),
      parseProtocol(
        '4 × 4 min, 3 min',
        warmUp: '4 min Z1 → 3 min Z2',
        coolDown: '5 min',
      ),
    );
    expect(placed.rangesOf(StepRole.warmUp), hasLength(2));
    expect(placed.rangesOf(StepRole.recovery), hasLength(3));
  });

  test('znajduje początek protokołu po rozgrzewce', () {
    final recording = recordingOf([
      (430, 0.5),
      ...intervalsOf(6, 180, rest: 180),
      (300, 0.4),
    ]);
    final work = _workOf(recording, '6 × 3 min, 3 min');
    expect(work, hasLength(6));
    for (final (index, (from, to)) in work.indexed) {
      expect(from, closeTo(430 + index * 360, 2), reason: 'początek $index');
      expect(to, closeTo(610 + index * 360, 2), reason: 'koniec $index');
    }
  });

  test('zmienne tempo bez przerwy to jeden odcinek wysiłku', () {
    final recording = recordingOf([
      (300, 0.5),
      for (var index = 0; index < 4; index++) ...[
        (60, 0.95),
        (120, 0.85),
        (120, 0.45),
      ],
      (300, 0.4),
    ]);
    final work = _workOf(recording, '4 × (1 min Z5 + 2 min Z4), 2 min Z1');
    expect(work, hasLength(4));
    for (final (index, (from, to)) in work.indexed) {
      expect(from, closeTo(300 + index * 300, 3), reason: 'początek $index');
      expect(to, closeTo(480 + index * 300, 3), reason: 'koniec $index');
    }
  });

  test('dociąga granice, gdy odcinki zaczynały się z opóźnieniem', () {
    // Każda przerwa trwała 8 s dłużej niż w planie.
    final recording = recordingOf([
      (430, 0.5),
      ...intervalsOf(5, 180, rest: 128),
      (300, 0.4),
    ]);
    final work = _workOf(recording, '5 × 3 min, 2 min');
    for (final (index, (from, to)) in work.indexed) {
      expect(from, closeTo(430 + index * 308, 3), reason: 'początek $index');
      expect(to, closeTo(610 + index * 308, 3), reason: 'koniec $index');
    }
  });

  test('z samego tętna trafia w początek z dokładnością do 15 s', () {
    final recording = recordingOf(
      [(430, 0.5), ...intervalsOf(4, 240, rest: 180), (300, 0.4)],
      channels: const {Channel.heartRate},
    );
    final work = _workOf(recording, '4 × 4 min, przerwa 3 min');
    expect(work.first.$1, closeTo(430, 15));
    // Długości zostają takie jak w planie, bo tętno ich nie pokaże.
    expect([for (final (from, to) in work) to - from], [240, 240, 240, 240]);
    expect(work[1].$1 - work[0].$2, 180);
  });

  test('odcinki na dystans kończą się po tylu metrach', () {
    final recording = recordingOf([
      (430, 0.5),
      ...intervalsOf(5, 187, rest: 120),
      (300, 0.4),
    ]);
    // 187 s po 4,275 m/s to 800 m.
    final work = _workOf(recording, '5 × 800 m, 2 min');
    expect(work, hasLength(5));
    for (final (index, (from, to)) in work.indexed) {
      expect(from, closeTo(430 + index * 307, 10), reason: 'początek $index');
      expect(to, closeTo(617 + index * 307, 10), reason: 'koniec $index');
    }
  });

  test('ciągły wysiłek trafia na najmocniejszą część', () {
    final recording = recordingOf(const [(600, 0.5), (1200, 0.85), (600, 0.4)]);
    final [(from, to)] = _workOf(recording, '20 min');
    expect(from, closeTo(600, 10));
    expect(to - from, 1200);
  });

  test('ciągły wysiłek ma dokładnie taką długość jak w planie', () {
    // Rozgrzewka była prawie tak mocna, więc kusi, żeby go wydłużyć.
    final recording = recordingOf(const [(600, 0.85), (1200, 0.9), (600, 0.3)]);
    final [(from, to)] = _workOf(recording, '20 min');
    expect(to - from, 1200);
  });

  test('krótki zryw po interwale go nie wydłuża', () {
    final recording = recordingOf(
      const [
        (430, 0.35),
        (180, 0.95),
        (10, 0.35),
        (15, 0.95),
        (155, 0.35),
        (180, 0.95),
        (300, 0.35),
      ],
      channels: const {Channel.speed},
    );
    final work = _workOf(recording, '2 × 3 min, 3 min');
    expect(work.first.$1, closeTo(430, 3));
    expect(work.first.$2, closeTo(610, 3));
  });

  test('zapis zatrzymany chwilę przed końcem jeszcze pasuje', () {
    final recording = recordingOf([
      ...intervalsOf(3, 240, rest: 180),
      (180, 0.35),
      (230, 0.95),
    ]);
    final work = _workOf(recording, '4 × 4 min, 3 min');
    expect(work, hasLength(4));
    expect(work.last.$2, recording.seconds);
  });

  test('ciągły wysiłek porównuje się z resztą zapisu', () {
    double clarityIn(List<Effort> efforts) =>
        placeProtocol(recordingOf(efforts), _protocol('20 min')).clarity;
    expect(
      clarityIn(const [(600, 0.4), (1200, 0.9), (600, 0.4)]),
      greaterThan(0.6),
    );
    // Po tych 20 minutach było prawie tak samo ciężko, więc nic ich nie
    // wyróżnia.
    expect(
      clarityIn(const [(300, 0), (1200, 0.9), (900, 0.85)]),
      lessThan(0.5),
    );
  });

  test('mówi, na ile protokół widać na wykresie', () {
    final recording = recordingOf([
      (430, 0.5),
      ...intervalsOf(6, 180, rest: 180),
      (300, 0.4),
    ]);
    final right = placeProtocol(recording, _protocol('6 × 3 min, 3 min'));
    final wrong = placeProtocol(recording, _protocol('5 × 6 min, 1 min'));
    expect(right.clarity, greaterThan(0.6));
    expect((right.isClear, wrong.isClear), (true, false));
  });

  test('ciągły wysiłek nie ma przerw, więc nie ma czego sprawdzić', () {
    final steady = placeProtocol(
      recordingOf(const [(1500, 0.7)]),
      _protocol('20 min'),
    );
    expect(steady.clarity, lessThan(0.5));
    expect(steady.isClear, isTrue);
  });

  group('schemat z rozgrzewką i rozchodzeniem', () {
    final scheme = parseProtocol(
      '4 × 4 min, 3 min',
      warmUp: '6 min',
      coolDown: '9 min',
    );
    // Każda zmiana prędkości 8 s po czasie ze schematu.
    final recording = recordingOf([
      (368, 0.4),
      ...intervalsOf(4, 240, rest: 180),
      (532, 0.3),
    ]);

    List<(int, int)> placedIn(Recording recording, {bool followsChart = true}) {
      final placed = placeProtocol(
        recording,
        scheme,
        followsChart: followsChart,
      );
      return secondsOf([for (final (step: _, :range) in placed.steps) range]);
    }

    test('obejmuje cały zapis, od rozgrzewki do końca', () {
      final steps = placedIn(recording);
      expect(steps, hasLength(9));
      expect(steps.first.$1, lessThan(10));
      expect(steps[1].$1, closeTo(368, 3));
      expect(steps.last.$2, recording.seconds);
    });

    test('co do sekundy trzyma się czasów, gdy granic się nie dociąga', () {
      final uneven = recordingOf([
        (368, 0.4),
        (252, 0.95),
        (168, 0.35),
        (240, 0.95),
        (180, 0.35),
        (228, 0.95),
        (192, 0.35),
        (240, 0.95),
        (532, 0.3),
      ]);
      final exact = placedIn(uneven, followsChart: false);
      expect(
        [for (final (from, to) in exact.sublist(1, 8)) to - from],
        [240, 180, 240, 180, 240, 180, 240],
      );
      final loose = placedIn(uneven);
      expect(loose[1].$2 - loose[1].$1, closeTo(252, 7));
      expect(loose[5].$2 - loose[5].$1, closeTo(228, 7));
    });

    test('zapis skończony wcześniej daje tyle odcinków, ile w nim jest', () {
      final short = recording.cut(rangeOf(0, 368 + 240 + 180 + 240 + 60));
      expect(placedIn(short), hasLength(5));
    });

    test('zegarek włączony dopiero po rozgrzewce', () {
      final late = recording.cut(rangeOf(330, recording.seconds));
      final steps = placedIn(late);
      expect(steps.first.$1, 0);
      expect(steps[1].$1, closeTo(38, 3));
    });
  });

  test('zapis krótszy niż jeden odcinek to czytelny błąd', () {
    final recording = recordingOf(const [(200, 0.6)]);
    expect(
      () => placeProtocol(recording, _protocol('4 × 4 min, 3 min')),
      throwsA(
        isA<ValidationException>().having(
          (error) => error.message,
          'message',
          contains('krótszy niż pierwszy odcinek'),
        ),
      ),
    );
  });

  test('dystans bez zmierzonej drogi to czytelny błąd', () {
    final recording = recordingOf(
      const [(1800, 0.6)],
      channels: const {Channel.heartRate},
    );
    expect(
      () => placeProtocol(recording, _protocol('4 × 800 m, 2 min')),
      throwsA(
        isA<ValidationException>().having(
          (error) => error.message,
          'message',
          contains('w minutach'),
        ),
      ),
    );
  });
}
