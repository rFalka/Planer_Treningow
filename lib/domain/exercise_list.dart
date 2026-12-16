import 'errors.dart';
import 'exercise.dart';
import 'int_range.dart';
import 'plan_notation.dart';
import 'text_cleaning.dart';

/// Lista ćwiczeń odczytana z tekstu, np. tabela rozgrzewki wklejona z PDF.
///
/// Rozumie oba układy, w jakich programy kopiują tabelę: cały wiersz w jednej
/// linii („Arm Circles 30 seconds”) i każdą komórkę w osobnej linii.
///
/// Nazwa bloku to wiersz bez liczby stojący bezpośrednio przed ćwiczeniem albo
/// wiersz zakończony dwukropkiem. Blok kończy się pustym wierszem albo wtedy,
/// gdy zmienia się rodzaj ćwiczenia, np. z powtórzeń na czas. Tekst tabeli nie
/// mówi, gdzie blok się kończy, a ta reguła pasuje do planów autora.
class ExerciseList {
  const ExerciseList._(this.exercises, this.skippedLines, this._text, this._at);

  factory ExerciseList.parse(String text) =>
      _ListReader(cleanText(text)).read();

  final List<Exercise> exercises;

  /// Wiersze, które nie opisują ćwiczenia, np. nagłówki. Kreator je pokazuje,
  /// żeby nic nie zniknęło po cichu.
  final List<String> skippedLines;

  final String _text;

  /// Numer wiersza, w którym zaczyna się każde z ćwiczeń.
  final List<int> _at;

  /// Tekst z pustym wierszem przed ćwiczeniem [index], czyli z blokiem
  /// zakończonym w tym miejscu.
  String endBlockBefore(int index) {
    final lines = _text.split('\n')..insert(_at[index], '');
    return lines.join('\n');
  }
}

/// Rodzaj pomiaru zapisany w tabeli.
enum _Unit { reps, time, lengths }

/// Wiersz tekstu po sklejeniu; `null` w miejscu tekstu oznacza pusty wiersz.
typedef _Row = ({int line, String? text});

class _ListReader {
  _ListReader(this._text);

  final String _text;
  final _exercises = <Exercise>[];
  final _startLines = <int>[];
  final _skipped = <String>[];

  /// Wiersze bez liczby, które czekają na rozstrzygnięcie, czy są nazwą
  /// ćwiczenia, bloku, czy nagłówkiem.
  var _pending = <_Row>[];

  /// Trwający blok i rodzaj jego ćwiczeń.
  String? _group;
  _Unit? _groupUnit;

  /// Długość toru, gdy plan podaje tylko liczbę długości.
  static const _defaultLengthMeters = 10;

  // Liczba serii to „2 x” albo osobna kolumna tabeli: „1 10 per side”.
  static const _amountPattern =
      r'(?:(?<sets>[1-9]\d?)(?:\s*x\s*|\s+))?'
      r'(?<amount>[1-9]\d{0,3}(?:\s*[-–]\s*\d{1,4})?)\s*'
      r'(?<unit>seconds?|sec\.?|s|minutes?|min\.?|reps?|powt\.?|lengths?|długoś\S*)?'
      r'\s*(?<side>per (?:side|arm|leg)|na stronę)?\s*(?:total|łącznie)?\s*'
      r'(?:\((?<note>[^)]*)\))?';

  static final _amountOnly = RegExp('^$_amountPattern\$', caseSensitive: false);
  static final _nameAndAmount = RegExp(
    '^(?<name>.*?\\D)\\s+$_amountPattern\$',
    caseSensitive: false,
  );

  /// Tytuł tabeli lub nagłówek kolumny, czyli nie nazwa bloku.
  static final _tableHeader = RegExp(
    r'^(?:exercise|ćwiczenie|sets|serie|.*\bwarm-?up|.*\brozgrzewka|'
    r'(?:exercise\s+)?(?:sets\s+)?duration\s*/\s*reps.*)$',
    caseSensitive: false,
  );
  static final _unitOnly = RegExp(
    r'^(?:seconds?|minutes?|reps?|lengths?|per (?:side|arm|leg)|na stronę|'
    r'total|łącznie)\b.*$',
    caseSensitive: false,
  );
  static final _startsLowercase = RegExp(r'^\p{Ll}', unicode: true);
  static final _singleDigit = RegExp(r'^[1-9]$');

  ExerciseList read() {
    _joinBrokenLines().forEach(_readRow);
    _skipPending();
    return ExerciseList._(
      List.unmodifiable(_exercises),
      List.unmodifiable(_skipped),
      _text,
      _startLines,
    );
  }

  /// Skleja wiersze, które PDF złamał w środku zdania.
  List<_Row> _joinBrokenLines() {
    final rows = <_Row>[];
    for (final (line, raw) in _text.split('\n').indexed) {
      final text = raw.trim().replaceAll(RegExp(' +'), ' ');
      final previous = rows.lastOrNull?.text;
      if (text.isEmpty) {
        rows.add((line: line, text: null));
      } else if (previous != null && _continues(previous, text)) {
        rows.last = (line: rows.last.line, text: '$previous $text');
      } else {
        rows.add((line: line, text: text));
      }
    }
    return rows;
  }

  static bool _continues(String previous, String next) {
    final openBracket = previous.lastIndexOf('(') > previous.lastIndexOf(')');
    if (openBracket || _unitOnly.hasMatch(next)) return true;
    // Liczba serii w osobnej kolumnie, a pod nią powtórzenia lub czas.
    if (_singleDigit.hasMatch(previous)) return _amountOnly.hasMatch(next);
    return _startsLowercase.hasMatch(next) &&
        !previous.endsWith(':') &&
        !_amountOnly.hasMatch(previous) &&
        !_nameAndAmount.hasMatch(previous);
  }

  void _readRow(_Row row) {
    final text = row.text;
    if (text == null) {
      // Pusty wiersz w środku czekających zapamiętuje się, bo oddziela tytuł
      // od nazwy bloku.
      _pending.isEmpty ? _group = null : _pending.add(row);
    } else if (_amountOnly.firstMatch(text) case final amount?) {
      _completePending(row, amount);
    } else if (_nameAndAmount.firstMatch(text) case final match?) {
      _add(row, match.namedGroup('name')!, match, block: _takeBlockName());
    } else if (_tableHeader.hasMatch(text)) {
      _skipPending();
      _skipped.add(text);
    } else if (text.endsWith(':')) {
      _skipPending();
      _startBlock(text.substring(0, text.length - 1).trim());
    } else {
      _pending.add(row);
    }
  }

  /// Wiersz z samą liczbą: ostatni wiersz przed nim to nazwa ćwiczenia,
  /// a te tuż przed nazwą to nazwa bloku.
  void _completePending(_Row amountRow, RegExpMatch amount) {
    final at = _pending.lastIndexWhere((row) => row.text != null);
    if (at < 0) {
      _skipped.add(amountRow.text!);
      return;
    }
    final name = _pending[at];
    _pending = _pending.sublist(0, at);
    _add(name, name.text!, amount, block: _takeBlockName());
  }

  /// Zabiera czekające wiersze: te bezpośrednio przed ćwiczeniem są nazwą
  /// bloku, a wcześniejsze, oddzielone pustym wierszem, są pomijane.
  String? _takeBlockName() {
    final start = _pending.lastIndexWhere((row) => row.text == null) + 1;
    final block = _pending.sublist(start);
    _pending = _pending.sublist(0, start);
    _skipPending();
    return block.isEmpty ? null : block.map((row) => row.text).join(' ');
  }

  void _skipPending() {
    _skipped.addAll(_pending.map((row) => row.text).nonNulls);
    _pending = [];
  }

  void _startBlock(String name) {
    _group = name;
    _groupUnit = null;
  }

  void _add(_Row row, String name, RegExpMatch match, {String? block}) {
    if (block != null) _startBlock(block);
    final unit = _unitOf(match);
    _groupUnit ??= unit;
    if (_groupUnit != unit) _group = null;
    try {
      _exercises.add(_build(name.trim(), unit, match));
      _startLines.add(row.line);
    } on ValidationException {
      // Np. „Dips 10-8”. Jeden błąd nie powinien odrzucać całej listy.
      _skipped.add(row.text!);
    }
  }

  static _Unit _unitOf(RegExpMatch match) =>
      switch ((match.namedGroup('unit') ?? '').toLowerCase()) {
        final unit when unit.startsWith(RegExp('[sm]')) => _Unit.time,
        final unit when unit.startsWith(RegExp('[ld]')) => _Unit.lengths,
        _ => _Unit.reps,
      };

  Exercise _build(String name, _Unit unit, RegExpMatch match) {
    final sets = int.parse(match.namedGroup('sets') ?? '1');
    final amount = IntRange.parse(match.namedGroup('amount')!);
    final perSide = match.namedGroup('side') != null;
    final notes = [?match.namedGroup('note')];
    return switch (unit) {
      _Unit.time => TimedExercise(
        name: name,
        // Zakres czasu, np. „20-30 s”, odlicza się do górnej granicy.
        duration: parseDuration('${amount.max} ${match.namedGroup('unit')}'),
        sets: sets,
        perSide: perSide,
        group: _group,
        notes: notes,
      ),
      _Unit.lengths => DistanceExercise(
        name: name,
        lengths: amount,
        lengthMeters: _defaultLengthMeters,
        sets: sets,
        perSide: perSide,
        group: _group,
        notes: notes,
      ),
      _Unit.reps => StrengthExercise(
        name: name,
        reps: amount,
        sets: sets,
        perSide: perSide,
        group: _group,
        notes: notes,
      ),
    };
  }
}
