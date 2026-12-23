import 'endurance_equipment.dart';
import 'errors.dart';
import 'language.dart';
import 'plan_notation.dart';
import 'text_cleaning.dart';

/// Protokół skopiowany w całości z tabeli „Endurance” w planie PDF:
/// rozgrzewka, tygodnie, rozchodzenie, nachylenie i wskazówki.
///
/// Rozdziela tylko tekst na pola formularza. Same odcinki czyta potem
/// formularz, więc błąd widać przy właściwym polu.
class ProtocolTable {
  ProtocolTable._();

  factory ProtocolTable.parse(String text) {
    final table = ProtocolTable._();
    final notes = <String>[];
    var section = _Section.header;
    final lines = cleanText(text)
        .replaceAll(_tableHeader, ' ')
        .replaceAll(_beforeLabel, '\n')
        .split('\n');
    for (final line in lines.map((line) => line.trim())) {
      if (line.isEmpty) continue;
      if (_warmUp.firstMatch(line) case final match?) {
        // W tym samym wierszu przed rozgrzewką stoi sprzęt i nazwa.
        table._readHeader(line.substring(0, match.start));
        section = _Section.warmUp;
        table._append(section, line.substring(match.end));
      } else if (_coolDown.firstMatch(line) case final match?) {
        section = _Section.coolDown;
        table._append(section, line.substring(match.end));
      } else if (_week.hasMatch(line)) {
        section = _Section.main;
        table._append(section, line, startsLine: true);
      } else if (_cues.firstMatch(line) case final match?) {
        section = _Section.notes;
        notes.add(line.substring(match.end));
      } else if (_incline.firstMatch(line) case final match?) {
        table.incline = double.parse(match[1]!.replaceFirst(',', '.'));
        section = _Section.notes;
        // Nachylenie ma swoje pole, ale zdanie bywa dłuższe.
        final rest = line.substring(match.end).replaceFirst(_leftover, '');
        if (rest.isNotEmpty) notes.add('- ${_capitalized(rest)}');
      } else if (section == _Section.notes ||
          section == _Section.main && _isSentence(line)) {
        section = _Section.notes;
        notes.add(line);
      } else if (section == _Section.header && !_length.hasMatch(line)) {
        table._readHeader(line);
      } else if (section == _Section.header) {
        section = _Section.main;
        table._append(section, table._withoutHeader(line));
      } else {
        table._append(section, line);
      }
    }
    table.notes = parseNotes(_joinSentences(notes));
    if (table.main.isEmpty) {
      throw ValidationException(
        tr(
          'Nie widzę tu części głównej, np. „Week 1: 6 x 120s, 120s '
              'recovery”. Skopiuj całą komórkę „Protocol” z planu.',
          'No main part here, e.g. “Week 1: 6 x 120s, 120s recovery”. Copy '
              'the whole “Protocol” cell from the plan.',
        ),
      );
    }
    return table;
  }

  /// `null`, gdy tekst nie nazywa sprzętu.
  EnduranceEquipment? equipment;

  /// Nazwa z kolumny „Parameter”, np. „VO2max”; pusta, gdy jej nie ma.
  String name = '';
  String warmUp = '';
  String main = '';
  String coolDown = '';

  /// Nachylenie w procentach; `null`, gdy tekst go nie podaje.
  double? incline;
  List<String> notes = const [];

  /// Odcina sprzęt i nazwę, gdy stoją w jednym wierszu z protokołem, np.
  /// „AirBike: 4 x 4 min”. Bez sprzętu cały wiersz jest protokołem.
  String _withoutHeader(String line) {
    final start = _protocolStart.firstMatch(line)?.start ?? 0;
    final header = line.substring(0, start);
    if (!_equipment.any((entry) => entry.$1.hasMatch(header))) return line;
    _readHeader(header.replaceFirst(RegExp(r'[\s:,–-]+$'), ''));
    return line.substring(start);
  }

  /// Sprzęt i nazwa sprzed protokołu, np. „Incline Treadmill VO2max”.
  void _readHeader(String text) {
    var rest = text;
    if (equipment == null) {
      for (final (pattern, found) in _equipment) {
        final match = pattern.firstMatch(rest);
        if (match == null) continue;
        equipment = found;
        rest = rest.replaceRange(match.start, match.end, ' ');
        break;
      }
    }
    if (equipment == EnduranceEquipment.treadmill) {
      rest = rest.replaceFirstMapped(_percent, (match) {
        incline = double.parse(match[1]!.replaceFirst(',', '.'));
        return ' ';
      });
    }
    name = [
      name,
      rest.replaceAll(RegExp(r'\s+'), ' ').trim(),
    ].where((part) => part.isNotEmpty).join(' ');
  }

  /// Dopisuje wiersz do części protokołu. Wiersz złamany przez PDF jest
  /// dalszym ciągiem poprzedniego, a nowy odcinek zaczyna się po strzałce.
  void _append(_Section section, String line, {bool startsLine = false}) {
    if (line.trim().isEmpty) return;
    String join(String before) => before.isEmpty
        ? line.trim()
        : '$before${startsLine ? '\n' : ' '}${line.trim()}';
    switch (section) {
      case _Section.warmUp:
        warmUp = join(warmUp);
      case _Section.main:
        main = join(main);
      case _Section.coolDown:
        coolDown = join(coolDown);
      case _Section.header || _Section.notes:
    }
  }

  /// Czy po ostatnim tygodniu zaczyna się zwykłe zdanie, a nie złamana
  /// przerwa, np. „recovery (Z1 pace)”.
  static bool _isSentence(String line) =>
      RegExp('^[-–•]|^[A-ZĄĆĘŁŃÓŚŹŻ][a-ząćęłńóśźż]').hasMatch(line) &&
      !_length.hasMatch(line);

  /// Zdanie złamane w środku wraca do jednego wiersza, a nowe, od wielkiej
  /// litery po kropce, staje się osobną uwagą.
  static String _joinSentences(List<String> lines) {
    final joined = StringBuffer();
    var endsSentence = true;
    for (final line in lines.where((line) => line.trim().isNotEmpty)) {
      final text = line.trim();
      final isBullet = RegExp('^[-–•]').hasMatch(text);
      final startsNew =
          isBullet || endsSentence && RegExp('^[A-ZĄĆĘŁŃÓŚŹŻ]').hasMatch(text);
      if (joined.isNotEmpty) joined.write(startsNew ? '\n' : ' ');
      joined.write(startsNew && !isBullet ? '- $text' : text);
      endsSentence = text.endsWith('.');
    }
    return joined.toString();
  }

  static String _capitalized(String text) =>
      text[0].toUpperCase() + text.substring(1);

  static final _tableHeader = RegExp(
    r'(?:endurance\s+)?equipment\s+parameter\s+protocol|^\s*endurance\s*$',
    caseSensitive: false,
    multiLine: true,
  );
  static final _warmUp = RegExp(
    r'(?:warm-?\s?up|rozgrzewka)\s*(?:\([^)]*\))?\s*:',
    caseSensitive: false,
  );
  static final _coolDown = RegExp(
    r'(?:cool-?\s?down|rozchodzenie|schłodzenie)\s*(?:\([^)]*\))?\s*:',
    caseSensitive: false,
  );
  static final _week = RegExp(
    r'^(?:week|tydzień|tyg\.?|w)\s*\d{1,2}(?:\s*[-–]\s*\d{1,2})?\s*:',
    caseSensitive: false,
  );
  static final _cues = RegExp(r'^(?:cues|wskazówki)\s*:', caseSensitive: false);
  static final _incline = RegExp(
    r'^(?:incline(?:\s+set)?(?:\s+at)?|nachylenie(?:\s+ustaw)?(?:\s+na)?)\s*:?'
    r'\s*(\d{1,2}(?:[.,]\d)?)\s*%',
    caseSensitive: false,
  );
  static final _leftover = RegExp(r'^[\s.,–-]+');

  /// Nachylenie przy nazwie bieżni, np. „Bieżnia 18%”.
  static final _percent = RegExp(r'\b(\d{1,2}(?:[.,]\d)?)\s*%');

  /// Odstęp przed etykietą nowej części. Część przeglądarek PDF kopiuje całą
  /// komórkę w jednym wierszu.
  static final _beforeLabel = RegExp(
    r'\s+(?=(?:(?:Warm-?\s?[Uu]p|Rozgrzewka|Cool-?\s?[Dd]own|Rozchodzenie|'
    r'Schłodzenie)\s*(?:\([^)]*\))?|(?:Week|Tydzień|Tyg\.?)\s*\d{1,2}'
    r'(?:\s*[-–]\s*\d{1,2})?|Cues|Wskazówki)\s*:|Incline set\b)',
  );

  /// Czas albo dystans, po którym poznaje się odcinek.
  static final _length = RegExp(
    r'\d\s*(?:min|m\b|km|s\b|sek|sec|h\b)|\d:\d\d',
    caseSensitive: false,
  );

  /// Początek zapisu odcinków razem z krotnością, np. „3 x (8 x 30 s”.
  static final _protocolStart = RegExp(
    r'(?:\d+\s*[x×]\s*\(?\s*)*\d[\d.,:-]*\s*'
    r'(?:min|m\b|km|s\b|sek|sec|h\b)',
    caseSensitive: false,
  );

  static final _equipment = [
    (
      RegExp(r'(?:incline\s+)?treadmill|bieżni[aę]', caseSensitive: false),
      EnduranceEquipment.treadmill,
    ),
    (
      RegExp(
        r'stair\s?-?climber|stair\s?-?master|step\s?mill|climb\s?mill|schody',
        caseSensitive: false,
      ),
      EnduranceEquipment.stairs,
    ),
    (
      RegExp(r'(?:air|assault|echo)\s?-?bike', caseSensitive: false),
      EnduranceEquipment.airBike,
    ),
    (RegExp(r'ski\s?-?erg', caseSensitive: false), EnduranceEquipment.skiErg),
    // „Rower” to po angielsku wioślarz, a po polsku rower, więc sam ten
    // wyraz niczego nie przesądza.
    (
      RegExp(
        r'row(?:ing)?\s?-?(?:machine|erg)|rowerg|wioślarz|concept\s?2',
        caseSensitive: false,
      ),
      EnduranceEquipment.rower,
    ),
    (
      RegExp(
        r'(?:stationary\s+|spin(?:ning)?\s+)?bike|rower(?:ek)?\s+stacjonarny',
        caseSensitive: false,
      ),
      EnduranceEquipment.bike,
    ),
  ];
}

enum _Section { header, warmUp, main, coolDown, notes }
