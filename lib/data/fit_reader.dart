import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../domain/errors.dart';
import '../domain/heart_rate_track.dart';
import '../domain/heart_rate_zones.dart';
import '../domain/language.dart';
import '../domain/recording/activity.dart';
import '../domain/recording/channel.dart';
import '../domain/recording/doubled_steps.dart';
import '../domain/recording/recording.dart';

// Pliki .fit zapisują zegarki Garmin i wiele innych urządzeń.
//
// Plik to nagłówek i ciąg wiadomości. Wiadomość z definicją mówi, z jakich
// pól składają się następne wiadomości tego samego typu, więc nieznane pola
// da się pominąć bez znajomości całego formatu. Aplikacja potrzebuje pomiarów
// z wiadomości „record” i rodzaju treningu.
//
// Garmin Connect daje oryginalny plik w archiwum ZIP, dlatego czyta się też
// takie.

/// Samo tętno, do dołączenia do treningu z aplikacji.
List<HeartRateSample> readHeartRate(Uint8List bytes) {
  final samples = [
    for (final sample in _read(bytes).samples)
      // Bez daty nie da się dopasować tętna do treningu.
      if (Recording.isDate(sample.time))
        if (sample.values[Channel.heartRate] case final beats?)
          (time: sample.time, beats: beats.round()),
  ];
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

/// Treningi z pliku, ze wszystkim, co zmierzył zegarek. Zwykle jest jeden,
/// a kilka, gdy zegarek zapisał razem np. pływanie, rower i bieg.
List<Recording> readRecordings(Uint8List bytes) {
  final (:samples, :sessions, :zones) = _read(bytes);
  final parts = [
    for (final session in sessions)
      if ([
            for (final sample in samples)
              if (!sample.time.isBefore(session.start) &&
                  sample.time.isBefore(session.end))
                sample,
          ]
          case final own when own.length > 1)
        (samples: own, activity: session.activity),
  ];
  // Plik urwany w połowie nie ma podsumowania, a jeden trening to wszystkie
  // pomiary, także te sprzed startu stopera.
  if (parts.length < 2) {
    return [
      _recordingFrom(
        samples,
        sessions.firstOrNull?.activity ?? Activity.other,
        zones,
      ),
    ];
  }
  return [
    for (final part in parts)
      _recordingFrom(part.samples, part.activity, zones),
  ];
}

/// Treningi ze wszystkich plików w archiwum ZIP, także zapakowanych osobno,
/// bo tak wychodzi zebranie kilku pobranych z Garmin Connect. Zwykły plik daje
/// to samo co [readRecordings].
///
/// Pliki, których nie da się odczytać, są pomijane; gdy nie ma żadnego
/// dobrego, rzuca [ValidationException]. Czyta dopiero, gdy ktoś sięga po
/// następny trening, więc między nimi ekran może się odświeżyć.
Iterable<Recording> readAllRecordings(Uint8List bytes) sync* {
  if (!_isZip(bytes)) {
    yield* readRecordings(bytes);
    return;
  }
  var isEmpty = true;
  AppException? problem;
  for (final file in _filesIn(bytes, depth: 2)) {
    final List<Recording> recordings;
    try {
      recordings = readRecordings(file);
    } on AppException catch (error) {
      problem ??= error;
      continue;
    }
    isEmpty = false;
    yield* recordings;
  }
  if (isEmpty) throw problem ?? ValidationException(_notFit);
}

/// Zawartość plików .fit z archiwum i z archiwów w środku, do [depth]
/// poziomów.
Iterable<Uint8List> _filesIn(Uint8List bytes, {required int depth}) sync* {
  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(bytes);
  } on Exception {
    return;
  }
  for (final file in archive) {
    final name = file.name.toLowerCase();
    // Trening jest dużo mniejszy; większy plik to coś innego.
    if (!file.isFile || file.size > _largestFile) continue;
    if (name.endsWith('.fit')) {
      if (_contentOf(file) case final content?) yield content;
    } else if (name.endsWith('.zip') && depth > 1) {
      if (_contentOf(file) case final content?) {
        yield* _filesIn(content, depth: depth - 1);
      }
    }
  }
}

const _largestFile = 50 * 1024 * 1024;

/// `null`, gdy tej części archiwum nie da się rozpakować.
Uint8List? _contentOf(ArchiveFile file) {
  try {
    return file.readBytes();
  } on Exception {
    return null;
  }
}

/// Zegarek liczy kroki jednej nogi, a w aplikacji są kroki obu.
Recording _recordingFrom(
  List<RecordSample> samples,
  Activity activity,
  HeartRateZones? zones,
) {
  final counted = [
    for (final (:time, :values) in samples)
      (
        time: time,
        values: {
          ...values,
          if (activity.hasSteps)
            if (values[Channel.cadence] case final steps?)
              Channel.cadence: steps * 2,
        },
      ),
  ];
  final recording = Recording.fromSamples(
    counted,
    activity: activity,
    zones: zones,
  );
  return activity == Activity.stairs
      ? _withCorrectedSteps(recording, counted)
      : recording;
}

Recording _withCorrectedSteps(Recording recording, List<RecordSample> samples) {
  final corrected = withoutDoubledSteps(samples);
  return withoutDoubledEasySteps(
    corrected == null
        ? recording
        : recording.withCorrected(
            Channel.cadence,
            Recording.fromSamples(corrected).valuesOf(Channel.cadence),
          ),
  );
}

/// Podsumowanie jednej dyscypliny z pliku.
typedef _Session = ({DateTime start, DateTime end, Activity activity});

typedef _Content = ({
  List<RecordSample> samples,
  List<_Session> sessions,
  HeartRateZones? zones,
});

_Content _read(Uint8List bytes) => _FitReader(_unpacked(bytes)).read();

/// Pierwszy plik .fit z archiwum, a plik bez archiwum bez zmian.
Uint8List _unpacked(Uint8List bytes) {
  if (!_isZip(bytes)) return bytes;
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

bool _isZip(Uint8List bytes) =>
    bytes.length > 4 && bytes[0] == 0x50 && bytes[1] == 0x4B;

String get _notFit => tr(
  'To nie jest plik .fit z treningiem. Wybierz oryginalny plik z zegarka, '
      'może być w archiwum ZIP.',
  'This is not a .fit file with a workout. Choose the original file from the '
      'watch, it can be in a ZIP archive.',
);

/// Numery wiadomości, z których korzysta aplikacja.
abstract final class _Message {
  static const session = 18;
  static const record = 20;

  /// Zdarzenia, w tym start i stop zegarka.
  static const event = 21;
  static const fieldDescription = 206;

  /// Czas w strefach, a przy nim ich granice.
  static const timeInZone = 216;
}

/// Jak zapisana jest liczba w polu.
enum _Type {
  uint8(size: 1, invalid: 0xFF),
  int8(size: 1, invalid: 0x7F),
  uint16(size: 2, invalid: 0xFFFF),
  int16(size: 2, invalid: 0x7FFF),
  uint32(size: 4, invalid: 0xFFFFFFFF),
  int32(size: 4, invalid: 0x7FFFFFFF),
  float32(size: 4, invalid: null),
  float64(size: 8, invalid: null),
  text(size: 1, invalid: null),
  unknown(size: 1, invalid: null);

  const _Type({required this.size, required this.invalid});

  /// Typ z pięciu ostatnich bitów numeru w definicji pola.
  factory _Type.of(int number) => switch (number & 0x1F) {
    0 || 2 || 10 || 13 => uint8,
    1 => int8,
    3 => int16,
    4 || 11 => uint16,
    5 => int32,
    6 || 12 => uint32,
    7 => text,
    8 => float32,
    9 => float64,
    // Liczb 64-bitowych nie ma w polach, z których korzysta aplikacja.
    _ => unknown,
  };

  final int size;

  /// Wartość, która w tym formacie znaczy „brak pomiaru”.
  final int? invalid;

  /// Pierwsza liczba z pola; `null`, gdy jej nie ma.
  double? read(ByteData data, int offset, int fieldSize, Endian endian) {
    if (fieldSize < size) return null;
    final value = switch (this) {
      uint8 => data.getUint8(offset),
      int8 => data.getInt8(offset),
      uint16 => data.getUint16(offset, endian),
      int16 => data.getInt16(offset, endian),
      uint32 => data.getUint32(offset, endian),
      int32 => data.getInt32(offset, endian),
      float32 => data.getFloat32(offset, endian),
      float64 => data.getFloat64(offset, endian),
      text || unknown => null,
    };
    return value == null || value == invalid || !value.isFinite
        ? null
        : value.toDouble();
  }
}

/// Pole w definicji wiadomości. [developer] to numer aplikacji na zegarek,
/// która je dodała; `null` w zwykłych polach.
typedef _Field = ({int number, int size, _Type type, int? developer});

/// Układ wiadomości jednego typu.
class _Definition {
  _Definition({
    required this.message,
    required this.endian,
    required this.fields,
  });

  final int message;
  final Endian endian;
  final List<_Field> fields;

  late final int size = fields.fold(0, (sum, field) => sum + field.size);
}

/// Pole dodane przez aplikację na zegarek: jak je czytać i czym jest.
typedef _ExtraField = ({_Type type, Channel channel, double scale});

class _FitReader {
  _FitReader(this._bytes) : _data = ByteData.sublistView(_bytes);

  final Uint8List _bytes;
  final ByteData _data;
  final _samples = <RecordSample>[];
  final _sessions = <_Session>[];

  /// Chwile, w których stoper ruszał i stawał.
  final _timer = <({DateTime time, bool isRunning})>[];
  HeartRateZones? _zones;

  /// Definicje według numeru, którego używają następne wiadomości.
  final _definitions = <int, _Definition>{};
  final _extraFields = <(int developer, int number), _ExtraField>{};

  /// Ostatni pełny czas, do którego odnoszą się skrócone znaczniki.
  int _time = 0;

  /// Droga zapisana w skrócie: suma i ostatni stan licznika.
  double _shortMeters = 0;
  int? _shortCounter;

  static const _timestampField = 253;
  static const _transition = 3;
  static const _zoneLimitsField = 6;
  static const _zoneKindField = 10;
  static const _maxBeatsField = 11;
  static const _thresholdField = 13;

  /// Strefy jako procent progu mleczanowego.
  static const _fromThreshold = 3;

  /// Zero czasu w plikach .fit.
  static final _epoch = DateTime.utc(1989, 12, 31);
  static const _noTime = 0xFFFFFFFF;

  static DateTime? _timeFrom(num? seconds) =>
      seconds == null || seconds == 0 || seconds == _noTime
      ? null
      : _epoch.add(Duration(milliseconds: (seconds * 1000).round()));

  /// Czyta pomiary ze wszystkich części pliku. Plik urwany w połowie daje to,
  /// co jest przed miejscem uszkodzenia.
  _Content read() {
    var offset = 0;
    if (!_startsPart(offset)) throw ValidationException(_notFit);
    while (_startsPart(offset)) {
      final header = _bytes[offset];
      final size = _data.getUint32(offset + 4, Endian.little);
      _definitions.clear();
      _extraFields.clear();
      _time = 0;
      _shortMeters = 0;
      _shortCounter = null;
      final end = offset + header + size;
      _readMessages(offset + header, end < _bytes.length ? end : _bytes.length);
      // Po danych są dwa bajty sumy kontrolnej, a potem czasem kolejna część.
      offset = end + 2;
    }
    return (
      samples: _withQuietTime(_withoutStrays(_samples)),
      sessions: _sessions,
      zones: _zones,
    );
  }

  /// Bez pomiarów odległych o ponad dobę od reszty. Ostatnia wiadomość przed
  /// uszkodzonym miejscem potrafi mieć przypadkową datę.
  static List<RecordSample> _withoutStrays(List<RecordSample> samples) {
    if (samples.isEmpty) return samples;
    final times = [for (final sample in samples) sample.time]..sort();
    final middle = times[times.length ~/ 2];
    return [
      for (final sample in samples)
        if (sample.time.difference(middle).abs() < const Duration(days: 1))
          sample,
    ];
  }

  /// Najdłuższa przerwa między pomiarami przy włączonym stoperze, którą się
  /// uzupełnia, i odstęp między dopisanymi pomiarami.
  static const _longestQuiet = Duration(minutes: 1);
  static const _quietStep = Duration(seconds: 10);

  /// Dopisuje pomiary tam, gdzie zegarek milczał, bo nic się nie zmieniało.
  ///
  /// Garmin w „inteligentnym zapisie” pomija takie sekundy, na wioślarzu
  /// nawet pół minuty z rzędu. Dopisane leżą na prostej między sąsiednimi,
  /// a pauzy zostają puste, bo o nich naprawdę nic nie wiadomo.
  List<RecordSample> _withQuietTime(List<RecordSample> samples) {
    // Bez zdarzeń stopera nie wiadomo, czy to nie pauza.
    if (samples.isEmpty || _timer.isEmpty) return samples;
    final sorted = [...samples]..sort((a, b) => a.time.compareTo(b.time));
    final pauses = _pauses;
    return [
      for (final (index, sample) in sorted.indexed) ...[
        sample,
        if (index + 1 < sorted.length)
          ..._between(sample, sorted[index + 1], pauses),
      ],
    ];
  }

  /// Od zatrzymania stopera do następnego startu.
  List<({DateTime from, DateTime to})> get _pauses {
    final events = [..._timer]..sort((a, b) => a.time.compareTo(b.time));
    final pauses = <({DateTime from, DateTime to})>[];
    DateTime? stopped;
    for (final (:time, :isRunning) in events) {
      if (!isRunning) {
        stopped ??= time;
      } else if (stopped != null) {
        pauses.add((from: stopped, to: time));
        stopped = null;
      }
    }
    return pauses;
  }

  static Iterable<RecordSample> _between(
    RecordSample before,
    RecordSample after,
    List<({DateTime from, DateTime to})> pauses,
  ) sync* {
    final gap = after.time.difference(before.time);
    if (gap <= _quietStep ||
        gap > _longestQuiet ||
        pauses.any(
          (pause) =>
              pause.from.isBefore(after.time) && pause.to.isAfter(before.time),
        )) {
      return;
    }
    for (var time = _quietStep; time < gap; time += _quietStep) {
      final share = time.inSeconds / gap.inSeconds;
      yield (
        time: before.time.add(time),
        values: {
          for (final MapEntry(key: channel, value: from)
              in before.values.entries)
            if (after.values[channel] case final to?)
              channel: channel.stopsAtOnce && (from == 0 || to == 0)
                  ? from
                  : from + (to - from) * share,
        },
      );
    }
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
      if (definition == null || offset + definition.size > end) return;
      if (isShort) _advanceTime(header & 0x1F);
      _readData(offset, definition);
      offset += definition.size;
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
        (
          number: _bytes[at + index * 3],
          size: _bytes[at + index * 3 + 1],
          type: _Type.of(_bytes[at + index * 3 + 2]),
          developer: null,
        ),
    ];
    at += count * 3;
    if (header & 0x20 != 0) {
      if (at >= end) return null;
      final extra = _bytes[at++];
      if (at + extra * 3 > end) return null;
      for (var index = 0; index < extra; index++) {
        final number = _bytes[at + index * 3];
        final developer = _bytes[at + index * 3 + 2];
        fields.add((
          number: number,
          size: _bytes[at + index * 3 + 1],
          type: _extraFields[(developer, number)]?.type ?? _Type.unknown,
          developer: developer,
        ));
      }
      at += extra * 3;
    }
    _definitions[header & 0x0F] = _Definition(
      message: message,
      endian: endian,
      fields: fields,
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
    final isNeeded = const {
      _Message.session,
      _Message.record,
      _Message.event,
      _Message.timeInZone,
      _Message.fieldDescription,
    }.contains(definition.message);
    final values = <int, double>{};
    final extra = <Channel, double>{};
    var short = <Channel, double>{};
    var limits = <int>[];
    var name = '';
    var units = '';
    var offset = start;
    for (final field in definition.fields) {
      if (field.developer case final developer?) {
        final description = _extraFields[(developer, field.number)];
        final value = field.type.read(
          _data,
          offset,
          field.size,
          definition.endian,
        );
        if (description != null && value != null) {
          extra[description.channel] = value * description.scale;
        }
      } else if (field.number == _timestampField && field.size == 4) {
        _time = _data.getUint32(offset, definition.endian);
      } else if (isNeeded) {
        if (field.type == _Type.text) {
          final text = _textAt(offset, field.size);
          if (field.number == 3) name = text;
          if (field.number == 8) units = text;
        } else if (field.number == _RecordField.short &&
            definition.message == _Message.record &&
            field.size == 3) {
          short = _readShort(offset);
        } else if (field.number == _zoneLimitsField &&
            definition.message == _Message.timeInZone) {
          limits = _bytes.sublist(offset, offset + field.size);
        } else {
          final value = field.type.read(
            _data,
            offset,
            field.size,
            definition.endian,
          );
          if (value != null) values[field.number] = value;
        }
      }
      offset += field.size;
    }
    switch (definition.message) {
      case _Message.record:
        _addSample({...short, ..._RecordField.channelsFrom(values), ...extra});
      case _Message.event:
        _addEvent(values);
      case _Message.session:
        _addSession(values);
      case _Message.timeInZone:
        _zones ??= _zonesFrom(
          limits,
          max: values[_maxBeatsField]?.round(),
          threshold: values[_zoneKindField] == _fromThreshold
              ? values[_thresholdField]?.round()
              : null,
        );
      case _Message.fieldDescription:
        _describeField(values, name: name, units: units);
    }
  }

  String _textAt(int offset, int size) => utf8
      .decode(_bytes.sublist(offset, offset + size), allowMalformed: true)
      .split('\u0000')
      .first;

  void _addSample(Map<Channel, double> values) {
    final time = _timeFrom(_time);
    if (time == null || values.isEmpty) return;
    _samples.add((time: time, values: values));
  }

  /// Zdarzenie zerowe to stoper: 0 znaczy start, a 1, 4, 8 i 9 różne rodzaje
  /// zatrzymania.
  void _addEvent(Map<int, double> values) {
    final time = _timeFrom(_time);
    final type = values[1]?.round();
    if (time == null || values[0] != 0 || type == null) return;
    if (type == 0 || const {1, 4, 8, 9}.contains(type)) {
      _timer.add((time: time, isRunning: type == 0));
    }
  }

  void _addSession(Map<int, double> values) {
    final end = _timeFrom(_time);
    final start = _timeFrom(values[2]);
    // Strefa zmian w triathlonie to nie trening.
    if (start == null || end == null || values[5] == _transition) return;
    final seconds = (values[7] ?? 0) / 1000;
    final stop = start.add(Duration(seconds: seconds.ceil()));
    _sessions.add((
      start: start,
      end: seconds > 0 ? stop : end,
      activity: Activity.fromCodes(values[5]?.round(), values[6]?.round()),
    ));
  }

  /// Strefy z górnych granic zapisanych w zegarku, od tej poniżej Z1. `null`,
  /// gdy zegarek ma inny układ stref niż aplikacja.
  static HeartRateZones? _zonesFrom(
    List<int> limits, {
    required int? max,
    required int? threshold,
  }) {
    const count = HeartRateZones.count;
    if (limits.length <= count || limits.take(count + 1).contains(0xFF)) {
      return null;
    }
    try {
      return HeartRateZones(
        max ?? limits[count],
        limits.sublist(0, count),
        threshold: threshold,
      );
    } on ValidationException {
      return null;
    }
  }

  /// Prędkość i droga upakowane w trzech bajtach. Droga to licznik, który
  /// przekręca się co 256 m.
  Map<Channel, double> _readShort(int offset) {
    final (first, second, third) = (
      _bytes[offset],
      _bytes[offset + 1],
      _bytes[offset + 2],
    );
    if (first == 0xFF && second == 0xFF && third == 0xFF) return {};
    final speed = first | (second & 0x0F) << 8;
    final counter = second >> 4 | third << 4;
    _shortMeters += ((counter - (_shortCounter ?? counter)) & 0xFFF) / 16;
    _shortCounter = counter;
    return {Channel.speed: speed / 100, Channel.distance: _shortMeters};
  }

  /// Opis pola dodanego przez aplikację na zegarek, np. moc z czujnika Stryd
  /// albo tempo z wioślarza. Pole mówi samo, którą zwykłą wartość zastępuje,
  /// a gdy nie mówi, zostaje nazwa.
  void _describeField(
    Map<int, double> values, {
    required String name,
    required String units,
  }) {
    final developer = values[0]?.round();
    final number = values[1]?.round();
    final type = values[2]?.round();
    if (developer == null || number == null || type == null) return;
    final replaced = values[14]?.round() == _Message.record
        ? _RecordField.channelOf(values[15]?.round())
        : null;
    final isPower =
        name.trim().toLowerCase() == 'power' &&
        units.trim().toLowerCase().startsWith('w');
    final channel = replaced ?? (isPower ? Channel.power : null);
    if (channel == null) return;
    _extraFields[(developer, number)] = (
      type: _Type.of(type),
      channel: channel,
      scale: 1 / (values[6] ?? 1),
    );
  }
}

/// Pola wiadomości „record” i ich przeliczniki.
abstract final class _RecordField {
  static const _latitude = 0;
  static const _longitude = 1;
  static const _altitude = 2;
  static const _heartRate = 3;
  static const _cadence = 4;
  static const _distance = 5;
  static const _speed = 6;
  static const _power = 7;

  /// Prędkość i droga w trzech bajtach.
  static const short = 8;
  static const _oscillation = 39;
  static const _contactTime = 41;
  static const _fineCadence = 52;
  static const _cadencePart = 53;
  static const _fineSpeed = 73;
  static const _fineAltitude = 78;
  static const _stepLength = 85;
  static const _breathing = 99;
  static const _fineBreathing = 108;

  /// Tętno z nadgarstka, gdy zwykłe pole ma je z pasa. Garmin tego pola nie
  /// opisuje; w 17 sprawdzonych plikach różniło się od zwykłego średnio
  /// o 2 uderzenia, a w jednym, z uszkodzonym pasem, o 22.
  static const _wristHeartRate = 136;

  /// Kąt w pliku jest liczbą, w której 2³¹ to 180 stopni.
  static const _degrees = 180 / 0x80000000;

  static Channel? channelOf(int? field) => switch (field) {
    _latitude => Channel.latitude,
    _longitude => Channel.longitude,
    _altitude || _fineAltitude => Channel.altitude,
    _heartRate => Channel.heartRate,
    _cadence => Channel.cadence,
    _distance => Channel.distance,
    _speed || _fineSpeed => Channel.speed,
    _power => Channel.power,
    _oscillation => Channel.oscillation,
    _contactTime => Channel.contactTime,
    _stepLength => Channel.stepLength,
    _breathing => Channel.breathing,
    _ => null,
  };

  /// Zwykłe pola przeliczone na jednostki kanałów. Dokładniejsze pola
  /// zastępują zwykłe, bo zegarki zapisują oba.
  static Map<Channel, double> channelsFrom(Map<int, double> values) => {
    if (values[_latitude] case final value?) Channel.latitude: value * _degrees,
    if (values[_longitude] case final value?)
      Channel.longitude: value * _degrees,
    if (values[_fineAltitude] ?? values[_altitude] case final value?)
      Channel.altitude: value / 5 - 500,
    // Zero zapisują zegarki, które nie czują pulsu.
    if (values[_heartRate] case final value? when value > 0)
      Channel.heartRate: value,
    if (values[_wristHeartRate] case final value? when value > 0)
      Channel.wristHeartRate: value,
    if (values[_fineCadence] case final value?)
      Channel.cadence: value / 256
    else if (values[_cadence] case final value?)
      Channel.cadence: value + (values[_cadencePart] ?? 0) / 128,
    if (values[_distance] case final value?) Channel.distance: value / 100,
    if (values[_fineSpeed] ?? values[_speed] case final value?)
      Channel.speed: value / 1000,
    Channel.power: ?values[_power],
    if (values[_oscillation] case final value?)
      Channel.oscillation: value / 100,
    if (values[_contactTime] case final value?) Channel.contactTime: value / 10,
    if (values[_stepLength] case final value?)
      Channel.stepLength: value / 10000,
    if (values[_fineBreathing] case final value?)
      Channel.breathing: value / 100
    else
      Channel.breathing: ?values[_breathing],
  };
}
