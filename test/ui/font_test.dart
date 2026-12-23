@TestOn('vm')
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// Znaki, które ma czcionka z [file], z tablicy `cmap` formatu 4 albo 12.
Set<int> _charactersIn(File file) {
  final data = ByteData.sublistView(file.readAsBytesSync());
  int at16(int offset) => data.getUint16(offset);
  int at32(int offset) => data.getUint32(offset);
  final tables = {
    for (var index = 0; index < at16(4); index++)
      String.fromCharCodes([
        for (var byte = 0; byte < 4; byte++)
          data.getUint8(12 + index * 16 + byte),
      ]): at32(
        12 + index * 16 + 8,
      ),
  };
  final map = tables['cmap']!;
  final characters = <int>{};
  for (var index = 0; index < at16(map + 2); index++) {
    final table = map + at32(map + 4 + index * 8 + 4);
    switch (at16(table)) {
      case 4:
        final count = at16(table + 6) ~/ 2;
        for (var segment = 0; segment < count; segment++) {
          final last = at16(table + 14 + segment * 2);
          final first = at16(table + 16 + count * 2 + segment * 2);
          characters.addAll([
            for (var code = first; code <= last && code < 0xFFFF; code++) code,
          ]);
        }
      case 12:
        for (var group = 0; group < at32(table + 12); group++) {
          final start = table + 16 + group * 12;
          characters.addAll([
            for (var code = at32(start); code <= at32(start + 4); code++) code,
          ]);
        }
    }
  }
  return characters;
}

void main() {
  test('aplikacja używa tylko znaków z dołączonej czcionki', () {
    // Po brakujący znak przeglądarka sięga na serwer Google, więc bez
    // internetu zostałby pusty prostokąt, a w sieci wyszłoby zapytanie na
    // zewnątrz.
    final known = _charactersIn(File('assets/fonts/Inter.ttf'));
    expect(known, containsAll('ąćęłńóśźżĄĆĘŁŃÓŚŹŻ−→≥×'.runes));

    final missing = <String>[];
    final sources = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));
    for (final file in sources) {
      for (final (index, line) in file.readAsLinesSync().indexed) {
        if (line.trimLeft().startsWith('//')) continue;
        for (final code in line.runes) {
          if (code < 127 || known.contains(code)) continue;
          missing.add('${file.path}:${index + 1} ${String.fromCharCode(code)}');
        }
      }
    }
    expect(missing, isEmpty);
  });
}
