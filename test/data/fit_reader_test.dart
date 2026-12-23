import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/fit_reader.dart';
import 'package:planer_treningow/domain/errors.dart';

import '../heart_rate.dart';

final _start = DateTime.utc(2026, 12, 21, 17);

int _at(int second) => FitFile.secondsOf(_start.add(Duration(seconds: second)));

/// Pomiary jako sekunda od [_start] i tętno.
List<(int, int)> _read(Uint8List bytes) => [
  for (final sample in readHeartRate(bytes))
    (sample.time.difference(_start).inSeconds, sample.beats),
];

Uint8List _zip(Map<String, List<int>> files) {
  final archive = Archive();
  for (final MapEntry(key: name, value: bytes) in files.entries) {
    archive.addFile(ArchiveFile.bytes(name, bytes));
  }
  return ZipEncoder().encodeBytes(archive);
}

Matcher _fails(String text) => throwsA(
  isA<ValidationException>().having(
    (error) => error.message,
    'message',
    contains(text),
  ),
);

void main() {
  test('czyta czas i tętno, a resztę pomija', () {
    final file = FitFile()
      // Wiadomość „session” ma pod numerem 3 co innego niż tętno.
      ..define(1, message: 18, fields: const [(253, 4), (3, 1)])
      ..add(1, [(_at(0), 4), (99, 1)])
      ..define(0, fields: const [(5, 4), (253, 4), (3, 1), (7, 2)])
      ..add(0, [(1234, 4), (_at(0), 4), (120, 1), (250, 2)])
      ..add(0, [(1240, 4), (_at(1), 4), (121, 1), (251, 2)]);
    expect(_read(file.build()), [(0, 120), (1, 121)]);
  });

  test('czyta liczby zapisane od najstarszego bajtu', () {
    final file = FitFile()
      ..define(0, endian: Endian.big)
      ..heartRate(_start, 120);
    expect(_read(file.build()), [(0, 120)]);
  });

  test('skrócony czas dolicza się do ostatniego pełnego', () {
    final file = FitFile()
      ..define(0)
      ..heartRate(_start, 120)
      ..define(1, fields: const [(3, 1)])
      ..addShort(1, _at(3), [(125, 1)])
      // Pięć bitów przekręca się co 32 s.
      ..addShort(1, _at(33), [(130, 1)])
      ..addShort(1, _at(33), [(131, 1)]);
    expect(_read(file.build()), [(0, 120), (3, 125), (33, 130), (33, 131)]);
  });

  test('pomija pola dodane przez aplikacje na zegarku', () {
    final file = FitFile()
      ..define(0, extra: const [(0, 2), (1, 4)])
      ..add(0, [(_at(0), 4), (120, 1), (7, 2), (8, 4)])
      ..add(0, [(_at(1), 4), (121, 1), (7, 2), (8, 4)]);
    expect(_read(file.build()), [(0, 120), (1, 121)]);
  });

  test('ta sama definicja może się w pliku zmienić', () {
    final file = FitFile()
      ..define(0)
      ..heartRate(_start, 120)
      ..define(0, fields: const [(3, 1), (253, 4)])
      ..add(0, [(121, 1), (_at(1), 4)]);
    expect(_read(file.build()), [(0, 120), (1, 121)]);
  });

  test('czyta wszystkie części połączonego pliku', () {
    final second = _start.add(const Duration(minutes: 5));
    expect(
      _read(
        Uint8List.fromList([
          ...fitFrom(_start, [120]),
          ...fitFrom(second, [140]),
        ]),
      ),
      [(0, 120), (300, 140)],
    );
  });

  test('definicje obowiązują tylko w swojej części pliku', () {
    final second = fitFrom(_start, [150, 151]);
    // Nagłówek ma 14 bajtów, a definicja 12; bez niej nie wiadomo, co jest
    // w wiadomościach.
    final body = second.sublist(26, second.length - 2);
    final broken = [...second.take(4), body.length, 0, 0, 0];
    expect(
      _read(
        Uint8List.fromList([
          ...fitFrom(_start, [120]),
          ...broken,
          ...second.sublist(8, 14),
          ...body,
          ...[0, 0],
        ]),
      ),
      [(0, 120)],
    );
  });

  test('urwany plik daje to, co przed uszkodzeniem', () {
    final bytes = fitFrom(_start, [120, 121, 122]);
    // Bez sumy kontrolnej i kawałka ostatniego pomiaru.
    expect(_read(bytes.sublist(0, bytes.length - 4)), [(0, 120), (1, 121)]);
    // Urwana sama definicja.
    expect(() => _read(bytes.sublist(0, 18)), _fails('nie ma pomiaru tętna'));
  });

  test('wiadomość bez definicji kończy odczyt', () {
    final file = FitFile()
      ..define(0)
      ..heartRate(_start, 120);
    final bytes = file.build();
    final broken = Uint8List.fromList(bytes);
    // Nagłówek pomiaru wskazuje na definicję, której nie było.
    broken[bytes.length - 2 - 6] = 5;
    expect(() => _read(broken), _fails('nie ma pomiaru tętna'));
  });

  test('pomija sekundy bez pomiaru i bez daty', () {
    final file = FitFile()
      ..define(0)
      ..add(0, [(1000, 4), (110, 1)])
      ..add(0, [(0xFFFFFFFF, 4), (111, 1)])
      ..add(0, [(_at(0), 4), (0xFF, 1)])
      ..add(0, [(_at(1), 4), (0, 1)])
      ..add(0, [(_at(2), 4), (120, 1)]);
    expect(_read(file.build()), [(2, 120)]);
  });

  test('Garmin Connect daje plik w archiwum ZIP', () {
    final fit = fitFrom(_start, [120, 121]);
    expect(
      _read(
        _zip({
          'opis.txt': [1, 2, 3],
          '123_ACTIVITY.FIT': fit,
        }),
      ),
      [(0, 120), (1, 121)],
    );
  });

  test('mówi, czemu pliku nie da się użyć', () {
    const notFit = 'To nie jest plik .fit';
    expect(() => readHeartRate(Uint8List(0)), _fails(notFit));
    expect(
      () => readHeartRate(Uint8List.fromList('{"plan": 1}'.codeUnits)),
      _fails(notFit),
    );
    expect(
      () => readHeartRate(
        _zip({
          'opis.txt': [1],
        }),
      ),
      _fails(notFit),
    );
    final zip = _zip({
      'a.fit': fitFrom(_start, [120]),
    });
    expect(
      () => readHeartRate(zip.sublist(0, zip.length ~/ 2)),
      _fails(notFit),
    );
    expect(
      () => readHeartRate(fitFrom(_start, [0xFF])),
      _fails('nie ma pomiaru tętna'),
    );
  });
}
