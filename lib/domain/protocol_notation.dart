import 'endurance_equipment.dart';
import 'endurance_protocol.dart';
import 'errors.dart';
import 'intensity.dart';
import 'language.dart';
import 'text_cleaning.dart';

// Odczyt protokołu w takim zapisie, jaki stoi w planach PDF, po polsku i po
// angielsku. Ten sam zapis trafia do pliku, więc wszystko, co wypisze
// [formatParts], musi się tu odczytać tak samo.

/// Czyta elementy protokołu rozdzielone strzałką, średnikiem albo nowym
/// wierszem, np. „6 min Z2 → 2 min Z4” albo „6 × 2 min, przerwa 2 min Z1”.
///
/// W części głównej ([isMain]) odcinek bez podanej intensywności ma „tempo
/// docelowe”. Pusty tekst daje pustą listę.
List<ProtocolPart> parseProtocolParts(String text, {bool isMain = false}) {
  final parts = [
    for (final chunk in _splitOutsideBrackets(cleanText(text), _partBreak))
      _parsePart(_normalize(chunk), isMain: isMain, text: chunk),
  ];
  // Samo „40 min Z1 recovery” to spokojny trening, a nie przerwa.
  return switch (parts) {
    [RestPart(:final length, :final intensity)] => [
      IntervalPart(
        lengths: [length],
        intensity: intensity ?? const TargetIntensity(),
      ),
    ],
    _ => parts,
  };
}

/// Cały protokół: część główna [main], a przed nią i po niej to, co podano.
EnduranceProtocol parseProtocol(
  String main, {
  String warmUp = '',
  String coolDown = '',
}) => EnduranceProtocol(
  warmUp: parseProtocolParts(warmUp),
  main: parseProtocolParts(main, isMain: true),
  coolDown: parseProtocolParts(coolDown),
);

final _partBreak = RegExp(r'→|->|=>|;|\n|\s\+\s');

/// W nawiasie plus nie potrzebuje odstępów, bo stoją w nim same odcinki.
final _stageBreak = RegExp(r'→|->|=>|;|\n|\+');

/// Dzieli [text] w miejscach [separator], ale nie wewnątrz nawiasów. Puste
/// kawałki pomija.
List<String> _splitOutsideBrackets(String text, RegExp separator) {
  final pieces = <String>[];
  var depth = 0, position = 0, start = 0;
  for (final match in separator.allMatches(text)) {
    for (; position < match.start; position++) {
      if (text[position] == '(') depth++;
      if (text[position] == ')' && depth > 0) depth--;
    }
    if (depth > 0) continue;
    pieces.add(text.substring(start, match.start));
    start = match.end;
  }
  pieces.add(text.substring(start));
  return [
    for (final piece in pieces)
      if (piece.trim() case final piece when piece.isNotEmpty) piece,
  ];
}

/// Jednolity zapis: małe litery, kropka w ułamkach i „x” jako mnożenie.
///
/// Czas na 500 m i km/h dostają własne znaki, bo ich „500 m” i ukośnik
/// wyglądałyby jak następny odcinek, a godziny zamieniają się na minuty.
String _normalize(String text) =>
    cleanText(text)
        .toLowerCase()
        .replaceAll('×', 'x')
        .replaceAllMapped(_decimalComma, (match) => '${match[1]}.${match[2]}')
        .replaceAllMapped(
          _splitPace,
          (match) =>
              ' split${int.parse(match[1]!) * 60 + double.parse(match[2]!)} ',
        )
        .replaceAll(_kmPerHour, ' kmh')
        .replaceAllMapped(
          _hoursAndMinutes,
          (match) => '${int.parse(match[1]!) * 60 + int.parse(match[2]!)} min',
        );

final _decimalComma = RegExp(r'(\d),(\d)');
final _splitPace = RegExp(
  r'(\d{1,2}):([0-5]\d(?:\.\d)?)\s*(?:/|na|per)\s*500\s*m?',
);
final _kmPerHour = RegExp(r'\s*km\s*/\s*(?:h|godz\.?)');
final _hoursAndMinutes = RegExp(
  '(\\d{1,2})\\s*(?:$_hours)\\s*(\\d{1,2})\\s*(?:$_minutes)(?![a-z])',
);

/// Jeden element z [normalized]; [text] to jego oryginalny zapis do
/// komunikatów.
ProtocolPart _parsePart(
  String normalized, {
  required bool isMain,
  required String text,
}) {
  if (_parseSequence(normalized, isMain: isMain, text: text) case final part?) {
    return part;
  }
  final rounds = _repeats.firstMatch(normalized);
  if (rounds != null && rounds[2]!.startsWith('(')) {
    return _parseRounds(
      int.parse(rounds[1]!),
      rounds[2]!,
      isMain: isMain,
      text: text,
    );
  }
  if (isMain && rounds == null && _isRest(normalized)) {
    final (:length, :intensity) = _parseSegment(normalized, text);
    return RestPart(length, intensity: intensity);
  }
  final set = _parseSet(normalized, isMain: isMain, text: text);
  if (set.repeats * set.lengths.length == 1 && set.recovery != null) {
    throw ValidationException(
      tr(
        'Przerwa w „$text” jest po jednym odcinku. Zapisz ją po strzałce, np. '
            '20 min → 5 min Z1.',
        'The recovery in “$text” follows a single interval. Write it after an '
            'arrow, e.g. 20 min → 5 min Z1.',
      ),
    );
  }
  return IntervalPart(
    lengths: set.lengths,
    intensity: set.intensity,
    repeats: set.repeats,
    recovery: set.recovery,
  );
}

/// Czy to jedna długość nazwana przerwą, np. „3 min przerwy Z1”.
bool _isRest(String normalized) =>
    _restWord.hasMatch(normalized) &&
    _lengths.allMatches(normalized).length == 1;

final _restWord = RegExp(
  '(?<![a-ząćęłńóśźż])(?:przerw[ayąęie]?|odpoczyn(?:ek|ku)|recovery|rest)'
  '(?![a-ząćęłńóśźż])',
);

/// Tekst „5 x (…), 3 min” rozłożony na części.
typedef _Bracketed = ({int repeats, String inside, String after});

/// `null`, gdy [normalized] nie jest nawiasem z krotnością albo bez niej.
_Bracketed? _readBracket(String normalized) {
  final repeated = _repeats.firstMatch(normalized);
  final body = repeated == null ? normalized : repeated[2]!;
  if (!body.startsWith('(')) return null;
  final end = _closingBracket(body);
  if (end == null) return null;
  return (
    repeats: repeated == null ? 1 : int.parse(repeated[1]!),
    inside: body.substring(1, end).trim(),
    after: body.substring(end + 1).replaceFirst(RegExp(r'^\s*[,/]'), '').trim(),
  );
}

/// Odcinki o różnej intensywności, np. „5 x (30 s z1 + 20 s z3 + 10 s z5)”
/// albo kilka takich serii; `null`, gdy w nawiasie jest coś innego.
SequencePart? _parseSequence(
  String normalized, {
  required bool isMain,
  required String text,
}) {
  final outer = _readBracket(normalized);
  if (outer == null) return null;
  Segment? pause(String after) =>
      after.isEmpty ? null : _parseSegment(after, text);

  final stages = _splitOutsideBrackets(outer.inside, _stageBreak);
  if (stages.length > 1) {
    return SequencePart(
      stages: [
        for (final stage in stages)
          ..._parseStage(stage, isMain: isMain, text: text),
      ],
      repeats: outer.repeats,
      recovery: pause(outer.after),
    );
  }
  final inner = _readBracket(outer.inside);
  if (inner == null) return null;
  final innerStages = _splitOutsideBrackets(inner.inside, _stageBreak);
  if (innerStages.length < 2) return null;
  return SequencePart(
    stages: [
      for (final stage in innerStages)
        ..._parseStage(stage, isMain: isMain, text: text),
    ],
    repeats: inner.repeats,
    rounds: outer.repeats,
    recovery: pause(inner.after),
    roundRecovery: pause(outer.after),
  );
}

/// Odcinek z nawiasu, np. „20 s z3” albo „przerwa 2 min z1”. Zapis z ukośnikiem,
/// np. „3 min z5 / 2 min z1”, to odcinek i jego przerwa.
List<Stage> _parseStage(
  String normalized, {
  required bool isMain,
  required String text,
}) {
  if (_repeats.hasMatch(normalized)) {
    throw ValidationException(
      tr(
        'W nawiasie w „$text” mogą stać tylko pojedyncze odcinki, np. '
            '30 s Z1 + 20 s Z3.',
        'Only single intervals can go in the brackets in “$text”, e.g. '
            '30 s Z1 + 20 s Z3.',
      ),
    );
  }
  if (_isRest(normalized)) {
    final (:length, :intensity) = _parseSegment(normalized, text);
    return [Stage(length, intensity: intensity, isRest: true)];
  }
  final set = _parseSet(normalized, isMain: isMain, text: text);
  return [
    for (final length in set.lengths) ...[
      Stage(length, intensity: set.intensity),
      if (set.recovery case (:final length, :final intensity)?)
        Stage(length, intensity: intensity, isRest: true),
    ],
  ];
}

final _repeats = RegExp(r'^(\d{1,3})\s*[x*]\s*(.+)$');

/// Serie odcinków, np. „3 x (8 x 30 s / 30 s), 3 min przerwy”; [body] to
/// tekst od nawiasu.
ProtocolPart _parseRounds(
  int rounds,
  String body, {
  required bool isMain,
  required String text,
}) {
  final end = _closingBracket(body);
  if (end == null) {
    throw ValidationException(
      tr(
        'Brakuje nawiasu zamykającego w „$text”.',
        'A closing bracket is missing in “$text”.',
      ),
    );
  }
  final set = _parseSet(
    body.substring(1, end).trim(),
    isMain: isMain,
    text: text,
  );
  final after = body.substring(end + 1).replaceFirst(RegExp(r'^\s*[,/]'), '');
  final between = after.trim().isEmpty ? null : _parseSegment(after, text);
  if (set.repeats * set.lengths.length > 1) {
    return IntervalPart(
      lengths: set.lengths,
      intensity: set.intensity,
      repeats: set.repeats,
      rounds: rounds,
      recovery: set.recovery,
      roundRecovery: between,
    );
  }
  // „6 x (2 min / 2 min)” to zwykłe interwały zapisane w nawiasie.
  if (between != null && set.recovery != null) {
    throw ValidationException(
      tr(
        'Dwie różne przerwy w „$text”. Zostaw jedną.',
        'Two different recoveries in “$text”. Keep one.',
      ),
    );
  }
  return IntervalPart(
    lengths: set.lengths,
    intensity: set.intensity,
    repeats: rounds,
    recovery: between ?? set.recovery,
  );
}

/// Miejsce nawiasu zamykającego ten, od którego zaczyna się [text]; `null`,
/// gdy go nie ma.
int? _closingBracket(String text) {
  var depth = 0;
  for (var index = 0; index < text.length; index++) {
    if (text[index] == '(') depth++;
    if (text[index] == ')' && --depth == 0) return index;
  }
  return null;
}

typedef _Set = ({
  List<SegmentLength> lengths,
  Intensity? intensity,
  int repeats,
  Segment? recovery,
});

/// Powtarzane odcinki z przerwą, np. „6 x 120s, 120s recovery (Z1 pace)”.
/// Pierwsza długość to wysiłek, a druga przerwa.
_Set _parseSet(
  String normalized, {
  required bool isMain,
  required String text,
}) {
  final repeated = _repeats.firstMatch(normalized);
  final body = repeated == null ? normalized : repeated[2]!;
  final lengths = _lengths.allMatches(body).toList();
  if (lengths.isEmpty) {
    throw ValidationException(
      tr(
        'Nie widzę długości odcinka w „$text”. Wpisz np. 2 min, 90 s albo '
            '800 m.',
        'No interval length in “$text”. Enter e.g. 2 min, 90 s or 800 m.',
      ),
    );
  }
  if (lengths.length > 2) {
    throw ValidationException(
      tr(
        'Za dużo odcinków w „$text”. Rozdziel je strzałką →, a w nawiasie '
            'plusem.',
        'Too many intervals in “$text”. Separate them with an arrow →, or '
            'with a plus inside brackets.',
      ),
    );
  }
  final work = lengths.first;
  final pause = lengths.length == 2 ? lengths.last : null;
  final around =
      '${body.substring(0, work.start)} '
      '${body.substring(work.end, pause?.start)}';
  return (
    lengths: _parseLengths(work, text),
    intensity:
        _parseIntensity(around, text) ??
        (isMain ? const TargetIntensity() : null),
    repeats: repeated == null ? 1 : int.parse(repeated[1]!),
    recovery: pause == null
        ? null
        : (
            length: _single(pause, text),
            intensity: _parseIntensity(body.substring(pause.end), text),
          ),
  );
}

/// Jeden odcinek, np. „3 min recovery between sets (Z1 pace)”.
Segment _parseSegment(String normalized, String text) {
  final lengths = _lengths.allMatches(normalized).toList();
  if (lengths.length != 1) {
    throw ValidationException(
      tr(
        'Nie rozumiem przerwy między seriami w „$text”. Wpisz np. 3 min Z1.',
        'Cannot read the recovery between sets in “$text”. Enter e.g. 3 min '
            'Z1.',
      ),
    );
  }
  final length = lengths.single;
  return (
    length: _single(length, text),
    intensity: _parseIntensity(
      '${normalized.substring(0, length.start)} '
      '${normalized.substring(length.end)}',
      text,
    ),
  );
}

const _hours = r'h(?:ours?|rs?)?|godz(?:in[ay]?|\.)?';
const _minutes = r"min(?:utes?|ut[ay]?|\.)?|'";
const _seconds = r's(?:ec(?:onds?|\.)?|ek(?:und[ay]?|\.)?)?|"';
const _kilometers = r'km|kilomet(?:ers?|res?|r(?:y|ów|a)?)';
const _metersUnit = r'm(?:et(?:ers?|res?|r(?:y|ów|a)?))?';

/// Długość odcinka: „1:30”, „2 min 30 s”, „120s”, „800 m”, „5 km” albo
/// piramida „4-6-8-6-4 min”.
final _lengths = RegExp(
  r'(\d{1,3}:[0-5]\d)(?!\d)|'
  '(\\d{1,3})\\s*(?:$_minutes)\\s*(\\d{1,2})\\s*(?:$_seconds)(?![a-z0-9%])|'
  '(\\d+(?:\\.\\d+)?(?:\\s*[-–]\\s*\\d+(?:\\.\\d+)?)*)\\s*'
  '(?:($_kilometers)|($_minutes)|($_seconds)|($_hours)|($_metersUnit))'
  '(?![a-ząćęłńóśźż0-9%])',
);

List<SegmentLength> _parseLengths(RegExpMatch match, String text) {
  if (match[1] case final clock?) {
    final [minutes, seconds] = clock.split(':').map(int.parse).toList();
    return [SegmentLength.time(Duration(minutes: minutes, seconds: seconds))];
  }
  if (match[2] case final minutes?) {
    return [
      SegmentLength.time(
        Duration(minutes: int.parse(minutes), seconds: int.parse(match[3]!)),
      ),
    ];
  }
  final values = [
    for (final value in match[4]!.split(RegExp('[-–]'))) double.parse(value),
  ];
  if (values.length == 2) {
    throw ValidationException(
      tr(
        '„${match[0]}” to zakres. Podaj jedną długość albo rozdziel odcinki '
            'strzałką →.',
        '“${match[0]}” is a range. Give one length or separate the intervals '
            'with an arrow →.',
      ),
    );
  }
  SegmentLength time(double value, int seconds) =>
      SegmentLength.time(Duration(seconds: (value * seconds).round()));
  SegmentLength distance(double value, int meters) =>
      SegmentLength.distance((value * meters).round());
  return [
    for (final value in values)
      if (match[5] != null)
        distance(value, 1000)
      else if (match[6] != null)
        time(value, 60)
      else if (match[7] != null)
        time(value, 1)
      else if (match[8] != null)
        time(value, 3600)
      else
        distance(value, 1),
  ];
}

SegmentLength _single(RegExpMatch match, String text) {
  final lengths = _parseLengths(match, text);
  if (lengths.length == 1) return lengths.single;
  throw ValidationException(
    tr(
      'Przerwa w „$text” ma mieć jedną długość.',
      'The recovery in “$text” needs one length.',
    ),
  );
}

/// Czyta intensywność z tekstu wokół długości; `null`, gdy jej nie ma.
///
/// Nieznane słowo jest błędem, bo pominięte po cichu mogło być ważne.
Intensity? _parseIntensity(String around, String text) {
  Intensity? found;
  var rest = around;
  for (final (pattern, build) in _intensities) {
    final match = pattern.firstMatch(rest);
    if (match == null) continue;
    // Dokładniejszy zapis stoi na liście wcześniej: „70% (strefa 2)” to 70%.
    found ??= build(match);
    rest = rest.replaceRange(match.start, match.end, ' ');
  }
  final unknown = [
    for (final word in rest.split(_wordBreak))
      if (word.isNotEmpty && !_fillers.contains(word)) word,
  ];
  if (unknown.isNotEmpty) {
    throw ValidationException(
      tr(
        'Nie rozumiem „${unknown.join(' ')}” w „$text”. Intensywność zapisz '
            'np. jako Z2, 70% HRmax, RPE 7, 90% FTP, 200 W, na maksa albo '
            'tempo docelowe.',
        'Cannot read “${unknown.join(' ')}” in “$text”. Write the intensity '
            'e.g. as Z2, 70% HRmax, RPE 7, 90% FTP, 200 W, all out or target '
            'pace.',
      ),
    );
  }
  return found;
}

final _wordBreak = RegExp(r'[\s,./()@~≈:&"„”-]+');

final List<(RegExp, Intensity Function(RegExpMatch match))> _intensities = [
  (
    RegExp(r'split(\d+(?:\.\d+)?)'),
    (match) => ExactIntensity(EnduranceMetric.split, double.parse(match[1]!)),
  ),
  (
    RegExp(r'(\d+(?:\.\d+)?)\s*kmh'),
    (match) => ExactIntensity(EnduranceMetric.speed, double.parse(match[1]!)),
  ),
  (
    RegExp(
      r'(?:^|[^a-z0-9])(\d{1,4})\s*w(?:at(?:ts?|ów|y)?)?(?![a-ząćęłńóśźż])',
    ),
    (match) => ExactIntensity(EnduranceMetric.power, double.parse(match[1]!)),
  ),
  (
    RegExp(r'(?:poziom(?:ie|em)?|level|lvl)\s*(\d{1,2})(?!\d)'),
    (match) => ExactIntensity(EnduranceMetric.level, double.parse(match[1]!)),
  ),
  (
    RegExp(
      r'(?:(\d{2,3})\s*%\s*(?:of\s+)?(?:ftp|mocy\s+progowej|threshold\s+power)'
      r'|ftp\s*(\d{2,3})\s*%)',
    ),
    (match) => ThresholdIntensity(int.parse(match[1] ?? match[2]!)),
  ),
  (
    RegExp(r'rpe[\s:=]*(\d{1,2})(?!\d)'),
    (match) => PerceivedIntensity(int.parse(match[1]!)),
  ),
  (
    RegExp(r'(\d{2,3})\s*%'),
    (match) => HeartRateIntensity(int.parse(match[1]!)),
  ),
  (
    RegExp(r'(?:z|zone|stref(?:[aąyę]|ie)?)\s*(\d)(?!\d)'),
    (match) => ZoneIntensity(int.parse(match[1]!)),
  ),
  (RegExp(r'target|docelow[a-ząęó]*'), (_) => const TargetIntensity()),
  // Na końcu, bo „70% max” to procent tętna maksymalnego, a nie sprint.
  (
    RegExp(
      r'(?<![a-ząćęłńóśźż])(?:na\s+(?:maksa|maxa|maks|max)|all[\s-]?out|'
      r'max(?:imal|imum)?|maks(?:ymaln[a-ząęćłńóśźż]*)?|sprint(?:s|y|em)?)'
      r'(?![a-ząćęłńóśźż])',
    ),
    (_) => const AllOutIntensity(),
  ),
];

/// Słowa, które nic nie zmieniają, np. „at” albo „tempo”.
const _fillers = {
  // angielskie
  'at', 'of', 'in', 'the', 'a', 'about', 'around', 'approx', 'pace', 'effort',
  'intensity', 'recovery', 'rest', 'easy', 'jog', 'walk', 'between', 'sets',
  'intervals', 'rounds', 'top', 'low', 'end', 'upper', 'lower', 'hr', 'hrmax',
  'heart', 'rate', 'zone', 'each', 'with', 'then',
  // polskie
  'w', 'przy', 'na', 'ok', 'około', 'tempo', 'tempie', 'przerwa', 'przerwy',
  'przerwą', 'odpoczynek', 'odpoczynku', 'trucht', 'truchtu', 'marsz',
  'marszu', 'między', 'seriami', 'odcinkami', 'interwałami', 'po', 'serii',
  'tętna', 'tętno', 'tętnie', 'górna', 'dolna', 'granica', 'góra', 'dół',
  'strefa', 'strefy', 'luźno', 'lekko', 'wysiłek', 'wysiłku', 'z', 'do', 'odc',
};
