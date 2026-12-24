import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/fit_reader.dart';
import 'package:planer_treningow/domain/errors.dart';

import '../recordings.dart';

Uint8List _zip(Map<String, List<int>> files) {
  final archive = Archive();
  for (final MapEntry(key: name, value: bytes) in files.entries) {
    archive.addFile(ArchiveFile.bytes(name, bytes));
  }
  return ZipEncoder().encodeBytes(archive);
}

/// Plik z biegiem trwającym [seconds].
Uint8List _run(int seconds) => fitFileOf(recordingOf([(seconds, 0.6)]));

List<int> _secondsIn(Uint8List bytes) => [
  for (final recording in readAllRecordings(bytes)) recording.seconds,
];

void main() {
  test('zwykły plik daje swoje treningi', () {
    expect(_secondsIn(_run(120)), [120]);
    expect(
      _secondsIn(
        fitFileWith([
          recordingOf([(120, 0.6)]),
          recordingOf([(180, 0.6)], start: DateTime.utc(2026, 12, 21, 19)),
        ]),
      ),
      [120, 180],
    );
  });

  test('z archiwum czyta wszystkie pliki, także zapakowane osobno', () {
    expect(
      _secondsIn(
        _zip({
          'treningi/a.fit': _run(120),
          'treningi/opis.txt': [1, 2, 3],
          'treningi/b.zip': _zip({'1_ACTIVITY.FIT': _run(180)}),
          'treningi/c.ZIP': _zip({
            '2_ACTIVITY.fit': _run(240),
            'jeszcze.zip': _zip({'za_głęboko.fit': _run(300)}),
          }),
        }),
      ),
      [120, 180, 240],
    );
  });

  test('pomija pliki, których nie da się odczytać', () {
    final good = _run(120);
    expect(
      _secondsIn(
        _zip({
          'uszkodzony.fit': [1, 2, 3],
          'uszkodzone.zip': [0x50, 0x4B, 3, 4, 5, 6, 7],
          'dobry.fit': good,
        }),
      ),
      [120],
    );
  });

  test('bez ani jednego dobrego mówi, co jest nie tak', () {
    Matcher fails(String text) => throwsA(
      isA<ValidationException>().having(
        (error) => error.message,
        'message',
        contains(text),
      ),
    );
    expect(
      () => _secondsIn(
        _zip({
          'opis.txt': [1],
        }),
      ),
      fails('To nie jest plik .fit'),
    );
    expect(
      () => _secondsIn(Uint8List.fromList([0x50, 0x4B, 3, 4, 5])),
      fails('To nie jest plik .fit'),
    );
    expect(() => _secondsIn(Uint8List(3)), fails('To nie jest plik .fit'));
  });

  test('czyta dopiero, gdy ktoś sięga po następny trening', () {
    final all = readAllRecordings(
      _zip({
        'a.fit': _run(120),
        'uszkodzony.fit': [1],
      }),
    );
    expect(all.first.seconds, 120);
  });
}
