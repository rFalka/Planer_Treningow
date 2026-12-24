import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/heart_rate_track.dart';

import '../heart_rate.dart';

final _start = DateTime(2026, 12, 21, 18);
final _addedAt = DateTime(2026, 12, 21, 20);

DateTime _at(int second) => _start.add(Duration(seconds: second));

/// Zapis z pomiarów w podanych sekundach.
HeartRateTrack _from(List<(int second, int beats)> samples) =>
    HeartRateTrack.fromSamples([
      for (final (second, beats) in samples) (time: _at(second), beats: beats),
    ], addedAt: _addedAt);

Matcher _fails(String text) => throwsA(
  isA<ValidationException>().having(
    (error) => error.message,
    'message',
    contains(text),
  ),
);

void main() {
  group('pomiary układają się w równe sekundy', () {
    test('krótka przerwa wypełnia się prostą, a dłuższa zostaje pusta', () {
      expect(_from([(0, 120), (1, 121), (5, 125)]).beats, [
        120,
        121,
        122,
        123,
        124,
        125,
      ]);
      final short = _from([(0, 120), (15, 135)]);
      expect(short.beats, isNot(contains(HeartRateTrack.missing)));
      final long = _from([(0, 120), (16, 136)]);
      expect(long.beats, hasLength(17));
      expect(
        long.beats.where((value) => value == HeartRateTrack.missing),
        hasLength(15),
      );
    });

    test('zapis co drugą sekundę nie zawyża średniej', () {
      // Między 120 i 121 jest 120,5. Zawsze w górę dałoby średnią o 0,25
      // większą od prawdziwej.
      final beats = _from([
        for (var index = 0; index <= 40; index++)
          (index * 2, 140 - (index - 20).abs()),
      ]).beats;
      expect(beats.take(5), [120, 120, 121, 121, 122]);
      expect(beats.skip(76), [122, 122, 121, 121, 120]);
      expect(beats.reduce((a, b) => a + b), 20 * (120 + 140) * 2 + 120);
    });

    test('kolejność nie ma znaczenia, a z dwóch w sekundzie zostaje jeden', () {
      final track = _from([(2, 122), (0, 120), (1, 121), (1, 150)]);
      expect(track.start, _start);
      expect(track.beats, hasLength(3));
      expect(track.beats.first, 120);
      expect(track.beats.last, 122);
    });

    test('pomija tętno, którego człowiek nie ma', () {
      expect(_from([(0, 120), (1, 251), (2, 24), (3, 120)]).beats, [
        120,
        120,
        120,
        120,
      ]);
      expect(_from([(0, 25), (1, 250)]).beats, [25, 250]);
    });

    test('nie przyjmuje pustego zapisu ani dłuższego niż doba', () {
      expect(() => _from([]), _fails('nie ma pomiaru'));
      expect(() => _from([(0, 0)]), _fails('nie ma pomiaru'));
      expect(
        () => _from([(0, 120), (24 * 3600 + 1, 120)]),
        _fails('więcej niż dobę'),
      );
      expect(_from([(0, 120), (24 * 3600, 120)]).beats, hasLength(86401));
    });
  });

  test('nie przyjmuje uszkodzonych wartości', () {
    expect(() => trackOf(_start, [(5, 24)]), _fails('uszkodzony'));
    expect(() => trackOf(_start, [(5, 251)]), _fails('uszkodzony'));
    expect(() => trackOf(_start, [(5, 0)]), _fails('nie ma pomiaru'));
  });

  test('fragment nie wychodzi poza zapis i pomija puste sekundy', () {
    final track = trackOf(_start, [(10, 100), (5, 0), (10, 140)]);
    expect(track.end, _at(25));
    expect(track.between(_at(-5), _at(3)), [100, 100, 100]);
    expect(track.between(_at(8), _at(16)), [100, 100, 140]);
    expect(track.between(_at(30), _at(40)), isEmpty);
    expect(track.secondsBetween(_at(-1), _at(1)), [0, 100]);
    expect(track.secondsBetween(_at(24), _at(27)), [140, 0, 0]);
  });

  test('każda sekunda jest jedna, także gdy zegary się mijają', () {
    // Aplikacja mierzy z dokładnością do milisekund, a zegarek do sekund.
    final track = trackOf(_start, [(10, 100)]);
    for (final shift in [0, 1, 499, 500, 501, 999]) {
      final from = _start.add(Duration(milliseconds: shift));
      for (var second = -3; second < 12; second++) {
        final moment = from.add(Duration(seconds: second));
        expect(
          track.secondsBetween(moment, moment.add(const Duration(seconds: 1))),
          hasLength(1),
          reason: '$shift ms, sekunda $second',
        );
      }
    }
  });

  test('wycięty fragment zna swój początek i chwilę dołączenia', () {
    final track = trackOf(_start, [(10, 100), (20, 0), (10, 140)]);
    final part = track.cut(_at(5), _at(35))!;
    expect(part.start, _at(5));
    expect(part.end, _at(35));
    expect(part.addedAt, track.addedAt);
    expect(part.between(part.start, part.end), [
      ...List.filled(5, 100),
      ...List.filled(5, 140),
    ]);
    expect(track.cut(_at(12), _at(28)), isNull);
    expect(track.cut(_at(-100), _at(1000)), track);
  });

  test('taki sam zapis jest równy niezależnie od strefy czasowej', () {
    final track = trackOf(_start, [(10, 100)]);
    final same = trackOf(_start.toUtc(), [
      (10, 100),
    ], addedAt: track.addedAt.toUtc());
    expect(same, track);
    expect(same.hashCode, track.hashCode);
    expect(trackOf(_start, [(9, 100), (1, 101)]), isNot(track));
    expect(trackOf(_start, [(11, 100)]), isNot(track));
    expect(trackOf(_at(1), [(10, 100)], addedAt: track.addedAt), isNot(track));
    expect(trackOf(_start, [(10, 100)], addedAt: _start), isNot(track));
  });
}
