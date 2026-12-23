import '../domain/errors.dart';
import '../domain/heart_rate_track.dart';
import '../domain/heart_rate_zones.dart';
import '../domain/language.dart';
import 'json_fields.dart';

Map<String, Object?> heartRateToJson(HeartRateTrack track) => {
  'start': track.start.toUtc().toIso8601String(),
  'addedAt': track.addedAt.toUtc().toIso8601String(),
  'beats': encodeBeats(track.beats),
};

/// Błędny zapis tętna znika, zamiast zabrać ze sobą wyniki treningu.
HeartRateTrack? heartRateFrom(JsonFields? fields) {
  if (fields == null) return null;
  try {
    return HeartRateTrack(
      start: fields.dateTime('start'),
      addedAt: fields.dateTime('addedAt'),
      beats: decodeBeats(fields.text('beats')),
    );
  } on AppException {
    return null;
  }
}

Map<String, Object?> zonesToJson(HeartRateZones zones) => {
  'max': zones.max,
  'zones': zones.starts,
};

/// Błędne strefy też znikają.
HeartRateZones? zonesFrom(JsonFields? fields) {
  if (fields == null) return null;
  try {
    return HeartRateZones(fields.number('max'), fields.list<int>('zones'));
  } on AppException {
    return null;
  }
}

/// Tętno jako tekst: „[95]mmnnl_[101]m”.
///
/// Pierwsza wartość stoi w nawiasie, a potem każda sekunda to jedna litera,
/// która mówi, o ile tętno się zmieniło: „m” to bez zmian, „n” o 1 więcej,
/// „l” o 1 mniej. Większy skok znowu jest liczbą w nawiasie, a „_” to sekunda
/// bez pomiaru. Taki tekst jest krótszy niż lista liczb i dobrze się
/// kompresuje w kodzie z wynikami.
String encodeBeats(List<int> beats) {
  final text = StringBuffer();
  int? previous;
  for (final value in beats) {
    if (value == HeartRateTrack.missing) {
      text.write(_gap);
      previous = null;
      continue;
    }
    final change = previous == null ? null : value - previous;
    text.write(
      change != null && change.abs() <= _largestStep
          ? String.fromCharCode(_same + change)
          : '[$value]',
    );
    previous = value;
  }
  return text.toString();
}

List<int> decodeBeats(String text) {
  final beats = <int>[];
  int? previous;
  for (final match in _token.allMatches(text)) {
    final token = match[0]!;
    if (token == _gap) {
      beats.add(HeartRateTrack.missing);
      previous = null;
    } else if (match[1] case final value?) {
      beats.add(previous = int.parse(value));
    } else if (previous != null && match[2] != null) {
      beats.add(previous += token.codeUnitAt(0) - _same);
    } else {
      throw StorageException(
        tr('Zapis tętna jest uszkodzony.', 'The heart rate data is damaged.'),
      );
    }
  }
  return beats;
}

const _gap = '_';
const _largestStep = 12;

/// Kod litery „m”, środka alfabetu.
const _same = 0x6D;

/// Liczba w nawiasie, litera zmiany albo dowolny inny znak, czyli błąd.
final _token = RegExp(r'\[(\d{1,3})\]|([a-y])|[\s\S]');
