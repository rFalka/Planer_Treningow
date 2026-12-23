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
  final protocol = _protocol(text);
  final fitted = fitProtocol(recording, protocol);
  return secondsOf([
    for (final (index, step) in protocol.steps.indexed)
      if (step.role == StepRole.work) fitted.steps[index],
  ]);
}

void main() {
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
        fitProtocol(recordingOf(efforts), _protocol('20 min')).clarity;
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
    final right = fitProtocol(recording, _protocol('6 × 3 min, 3 min'));
    final wrong = fitProtocol(recording, _protocol('5 × 6 min, 1 min'));
    expect(right.clarity, greaterThan(0.6));
    expect(wrong.clarity, lessThan(0.35));
  });

  test('protokół dłuższy niż zapis to czytelny błąd', () {
    final recording = recordingOf(const [(600, 0.6)]);
    expect(
      () => fitProtocol(recording, _protocol('4 × 4 min, 3 min')),
      throwsA(
        isA<ValidationException>().having(
          (error) => error.message,
          'message',
          contains('dłuższy niż zapis'),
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
      () => fitProtocol(recording, _protocol('4 × 800 m, 2 min')),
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
