import 'errors.dart';
import 'exercise.dart';
import 'int_range.dart';
import 'plan_notation.dart';
import 'text_cleaning.dart';

/// Lista ćwiczeń odczytana z tekstu, np. tabela rozgrzewki wklejona z PDF.
///
/// Każde ćwiczenie to jeden wiersz: nazwa, a po niej czas, powtórzenia albo
/// długości toru, np. „Arm Circles 30 seconds” lub „Plank 2 x 20s”.
/// Wiersz zakończony dwukropkiem nadaje nazwę bloku następnym ćwiczeniom, aż
/// do pustego wiersza.
class ExerciseList {
  const ExerciseList._(this.exercises, this.skippedLines);

  factory ExerciseList.parse(String text) {
    final exercises = <Exercise>[];
    final skipped = <String>[];
    String? group;
    final lines = cleanText(text).replaceAll(RegExp(' +'), ' ').split('\n');
    for (final line in lines.map((line) => line.trim())) {
      if (line.isEmpty) {
        group = null;
      } else if (line.endsWith(':')) {
        group = line.substring(0, line.length - 1).trim();
      } else {
        final exercise = _tryParseLine(line, group);
        exercise == null ? skipped.add(line) : exercises.add(exercise);
      }
    }
    return ExerciseList._(
      List.unmodifiable(exercises),
      List.unmodifiable(skipped),
    );
  }

  final List<Exercise> exercises;

  /// Wiersze bez liczby na końcu, np. nagłówki. Kreator je pokazuje, żeby nic
  /// nie zniknęło po cichu.
  final List<String> skippedLines;

  /// Długość toru, gdy plan podaje tylko liczbę długości.
  static const _defaultLengthMeters = 10;

  // Liczba serii to „2 x” albo osobna kolumna tabeli: „Toe Touch Twist 1 10”.
  static final _line = RegExp(
    r'^(?<name>.*?\D)\s+(?:(?<sets>[1-9]\d?)(?:\s*x\s*|\s+))?'
    r'(?<amount>[1-9]\d{0,3}(?:\s*[-–]\s*\d{1,4})?)\s*'
    r'(?<unit>seconds?|sec\.?|s|minutes?|min\.?|reps?|powt\.?|lengths?|długoś\S*)?'
    r'\s*(?<side>per side|na stronę)?\s*(?:total|łącznie)?\s*'
    r'(?:\((?<note>[^)]*)\))?$',
    caseSensitive: false,
  );

  /// Wiersz z niemożliwą wartością, np. „Dips 10-8”, też jest pomijany: jeden
  /// błąd nie powinien odrzucać całej wklejonej listy.
  static Exercise? _tryParseLine(String line, String? group) {
    try {
      return _parseLine(line, group);
    } on ValidationException {
      return null;
    }
  }

  static Exercise? _parseLine(String line, String? group) {
    final match = _line.firstMatch(line);
    if (match == null) return null;
    final name = match.namedGroup('name')!.trim();
    final sets = int.parse(match.namedGroup('sets') ?? '1');
    final amount = match.namedGroup('amount')!;
    final unit = (match.namedGroup('unit') ?? '').toLowerCase();
    final perSide = match.namedGroup('side') != null;
    final notes = [?match.namedGroup('note')];

    if (unit.startsWith('s') || unit.startsWith('m')) {
      // Zakres czasu, np. „20-30 s”, odlicza się do górnej granicy.
      final longest = IntRange.parse(amount).max;
      return TimedExercise(
        name: name,
        duration: parseDuration('$longest $unit'),
        sets: sets,
        perSide: perSide,
        group: group,
        notes: notes,
      );
    }
    if (unit.startsWith('l') || unit.startsWith('d')) {
      return DistanceExercise(
        name: name,
        lengths: IntRange.parse(amount),
        lengthMeters: _defaultLengthMeters,
        sets: sets,
        perSide: perSide,
        group: group,
        notes: notes,
      );
    }
    return StrengthExercise(
      name: name,
      reps: IntRange.parse(amount),
      sets: sets,
      perSide: perSide,
      group: group,
      notes: notes,
    );
  }
}
