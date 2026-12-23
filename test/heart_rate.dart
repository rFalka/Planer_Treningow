import 'dart:typed_data';

import 'package:planer_treningow/domain/heart_rate_track.dart';

// Wspólne dane do testów tętna.

/// Zapis złożony z kolejnych fragmentów: tyle sekund z takim tętnem. Zero to
/// sekundy bez pomiaru.
HeartRateTrack trackOf(
  DateTime start,
  List<(int seconds, int beats)> parts, {
  DateTime? addedAt,
}) => HeartRateTrack(
  start: start,
  beats: [
    for (final (seconds, beats) in parts)
      for (var second = 0; second < seconds; second++) beats,
  ],
  addedAt: addedAt ?? start.add(const Duration(hours: 2)),
);

/// Buduje pliki .fit: tyle formatu, ile potrzeba do sprawdzenia odczytu.
class FitFile {
  final _body = BytesBuilder();
  final _definitions = <int, Endian>{};

  static const recordMessage = 20;

  /// Typy z formatu .fit, których używają testy.
  static const signed32 = 0x85;
  static const text = 0x07;
  static const float32 = 0x88;
  static const _unsigned = {1: 0x02, 2: 0x84, 4: 0x86};

  /// Pola: numer i liczba bajtów. Typ to zwykła liczba bez znaku, chyba że
  /// [types] podaje inny. [extra] to pola dodane przez aplikację na zegarku.
  void define(
    int local, {
    int message = recordMessage,
    Endian endian = Endian.little,
    List<(int number, int size)> fields = const [(253, 4), (3, 1)],
    Map<int, int> types = const {},
    List<(int number, int size)> extra = const [],
  }) {
    _definitions[local] = endian;
    _body
      ..addByte(0x40 | (extra.isEmpty ? 0 : 0x20) | local)
      ..addByte(0)
      ..addByte(endian == Endian.little ? 0 : 1)
      ..add(_number(message, 2, endian))
      ..addByte(fields.length);
    for (final (number, size) in fields) {
      _body.add([number, size, types[number] ?? _unsigned[size] ?? 0x0D]);
    }
    if (extra.isEmpty) return;
    _body.addByte(extra.length);
    for (final (number, size) in extra) {
      _body.add([number, size, 0]);
    }
  }

  /// Wiadomość według definicji [local]: wartości z liczbą ich bajtów.
  void add(int local, List<(int value, int size)> values) {
    _body.addByte(local);
    _addValues(local, values);
  }

  /// Wiadomość z gotowymi bajtami, np. z napisem.
  void addBytes(int local, List<int> bytes) => _body
    ..addByte(local)
    ..add(bytes);

  /// Wiadomość ze skróconym czasem: pięć ostatnich bitów [offset].
  void addShort(int local, int offset, List<(int value, int size)> values) {
    _body.addByte(0x80 | local << 5 | offset & 0x1F);
    _addValues(local, values);
  }

  void _addValues(int local, List<(int value, int size)> values) {
    for (final (value, size) in values) {
      _body.add(_number(value, size, _definitions[local]!));
    }
  }

  /// Pomiar tętna w chwili [time] przy zwykłej definicji 0.
  void heartRate(DateTime time, int beats) =>
      add(0, [(secondsOf(time), 4), (beats, 1)]);

  /// Czas w plikach .fit: sekundy od końca 1989 roku.
  static int secondsOf(DateTime time) =>
      time.difference(DateTime.utc(1989, 12, 31)).inSeconds;

  static List<int> _number(int value, int size, Endian endian) {
    final bytes = [
      for (var index = 0; index < size; index++) (value >> 8 * index) & 0xFF,
    ];
    return endian == Endian.little ? bytes : bytes.reversed.toList();
  }

  Uint8List build() {
    final body = _body.toBytes();
    return Uint8List.fromList([
      ...[14, 0x20, 0, 0],
      ..._number(body.length, 4, Endian.little),
      ...'.FIT'.codeUnits,
      ...[0, 0],
      ...body,
      ...[0, 0],
    ]);
  }
}

/// Plik z pomiarem [beats] w kolejnych sekundach od [start].
Uint8List fitFrom(DateTime start, List<int> beats) {
  final file = FitFile()..define(0);
  for (final (second, value) in beats.indexed) {
    file.heartRate(start.add(Duration(seconds: second)), value);
  }
  return file.build();
}
