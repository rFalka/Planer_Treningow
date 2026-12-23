import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../domain/errors.dart';
import '../domain/heart_rate_track.dart';
import '../domain/language.dart';

/// Tętno z pliku .fit, który zapisują zegarki Garmin i wiele innych.
///
/// Plik to nagłówek i ciąg wiadomości. Wiadomość z definicją mówi, z jakich
/// pól składają się następne wiadomości tego samego typu, więc nieznane pola
/// da się pominąć bez znajomości całego formatu. Aplikacja potrzebuje tylko
/// czasu i tętna z wiadomości „record”.
///
/// Garmin Connect daje oryginalny plik w archiwum ZIP, dlatego czyta się też
/// takie.
List<HeartRateSample> readHeartRate(Uint8List bytes) {
  final samples = _FitReader(_unpacked(bytes)).read();
  if (samples.isEmpty) {
    throw ValidationException(
      tr(
        'W tym pliku nie ma pomiaru tętna.',
        'There is no heart rate in this file.',
      ),
    );
  }
  return samples;
}

/// Pierwszy plik .fit z archiwum, a plik bez archiwum bez zmian.
Uint8List _unpacked(Uint8List bytes) {
  final isZip = bytes.length > 4 && bytes[0] == 0x50 && bytes[1] == 0x4B;
  if (!isZip) return bytes;
  try {
    for (final file in ZipDecoder().decodeBytes(bytes)) {
      if (file.isFile && file.name.toLowerCase().endsWith('.fit')) {
        return file.readBytes() ?? Uint8List(0);
      }
    }
  } on Exception {
    // Uszkodzone archiwum kończy się tym samym komunikatem.
  }
  throw ValidationException(_notFit);
}

String get _notFit => tr(
  'To nie jest plik .fit z treningiem. Wybierz oryginalny plik z zegarka, '
      'może być w archiwum ZIP.',
  'This is not a .fit file with a workout. Choose the original file from the '
      'watch, it can be in a ZIP archive.',
);

/// Pole w definicji wiadomości.
typedef _Field = ({int number, int size});

/// Układ wiadomości jednego typu.
class _Definition {
  _Definition({
    required this.message,
    required this.endian,
    required this.fields,
    required this.extraSize,
  });

  final int message;
  final Endian endian;
  final List<_Field> fields;

  /// Rozmiar pól dodanych przez twórców aplikacji na zegarek.
  final int extraSize;
}

class _FitReader {
  _FitReader(this._bytes) : _data = ByteData.sublistView(_bytes);

  final Uint8List _bytes;
  final ByteData _data;
  final _samples = <HeartRateSample>[];

  /// Definicje według numeru, którego używają następne wiadomości.
  final _definitions = <int, _Definition>{};

  /// Ostatni pełny czas, do którego odnoszą się skrócone znaczniki.
  int _time = 0;

  static const _recordMessage = 20;
  static const _timestampField = 253;
  static const _heartRateField = 3;

  /// Zero czasu w plikach .fit.
  static final _epoch = DateTime.utc(1989, 12, 31);

  /// Mniejsze liczby to czas od włączenia zegarka, a nie data.
  static const _earliestDate = 0x10000000;
  static const _noDate = 0xFFFFFFFF;

  /// Czyta pomiary ze wszystkich części pliku. Plik urwany w połowie daje to,
  /// co jest przed miejscem uszkodzenia.
  List<HeartRateSample> read() {
    var offset = 0;
    if (!_startsPart(offset)) throw ValidationException(_notFit);
    while (_startsPart(offset)) {
      final header = _bytes[offset];
      final size = _data.getUint32(offset + 4, Endian.little);
      _definitions.clear();
      _time = 0;
      final end = offset + header + size;
      _readMessages(offset + header, end < _bytes.length ? end : _bytes.length);
      // Po danych są dwa bajty sumy kontrolnej, a potem czasem kolejna część.
      offset = end + 2;
    }
    return _samples;
  }

  /// Czy od [offset] zaczyna się nagłówek z podpisem „.FIT”.
  bool _startsPart(int offset) =>
      offset + 12 <= _bytes.length &&
      _bytes[offset] >= 12 &&
      ascii.decode(
            _bytes.sublist(offset + 8, offset + 12),
            allowInvalid: true,
          ) ==
          '.FIT';

  void _readMessages(int start, int end) {
    var offset = start;
    while (offset < end) {
      final header = _bytes[offset++];
      final isShort = header & 0x80 != 0;
      if (!isShort && header & 0x40 != 0) {
        final next = _readDefinition(offset, end, header);
        if (next == null) return;
        offset = next;
        continue;
      }
      final definition =
          _definitions[isShort ? (header >> 5) & 0x03 : header & 0x0F];
      if (definition == null) return;
      final size = definition.fields.fold(
        definition.extraSize,
        (sum, field) => sum + field.size,
      );
      if (offset + size > end) return;
      if (isShort) _advanceTime(header & 0x1F);
      _readData(offset, definition);
      offset += size;
    }
  }

  /// Zapamiętuje definicję i zwraca miejsce za nią; `null`, gdy plik się
  /// urywa.
  int? _readDefinition(int offset, int end, int header) {
    if (offset + 5 > end) return null;
    final endian = _bytes[offset + 1] == 0 ? Endian.little : Endian.big;
    final message = _data.getUint16(offset + 2, endian);
    final count = _bytes[offset + 4];
    var at = offset + 5;
    if (at + count * 3 > end) return null;
    final fields = <_Field>[
      for (var index = 0; index < count; index++)
        (number: _bytes[at + index * 3], size: _bytes[at + index * 3 + 1]),
    ];
    at += count * 3;
    var extraSize = 0;
    if (header & 0x20 != 0) {
      if (at >= end) return null;
      final extra = _bytes[at++];
      if (at + extra * 3 > end) return null;
      for (var index = 0; index < extra; index++) {
        extraSize += _bytes[at + index * 3 + 1];
      }
      at += extra * 3;
    }
    _definitions[header & 0x0F] = _Definition(
      message: message,
      endian: endian,
      fields: fields,
      extraSize: extraSize,
    );
    return at;
  }

  /// Skrócony znacznik to pięć ostatnich bitów czasu. Mniejszy niż poprzedni
  /// znaczy, że licznik się przekręcił.
  void _advanceTime(int offset) {
    final last = _time & 0x1F;
    _time += offset >= last ? offset - last : offset - last + 0x20;
  }

  void _readData(int start, _Definition definition) {
    var offset = start;
    int? beats;
    for (final field in definition.fields) {
      if (field.number == _timestampField && field.size == 4) {
        _time = _data.getUint32(offset, definition.endian);
      } else if (definition.message == _recordMessage &&
          field.number == _heartRateField &&
          field.size == 1) {
        beats = _bytes[offset];
      }
      offset += field.size;
    }
    // 255 to w tym formacie „brak pomiaru”, a zero zapisują zegarki, które
    // nie czują pulsu.
    if (beats == null || beats == 0xFF || beats == 0) return;
    if (_time < _earliestDate || _time == _noDate) return;
    _samples.add((time: _epoch.add(Duration(seconds: _time)), beats: beats));
  }
}
