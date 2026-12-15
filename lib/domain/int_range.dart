import 'errors.dart';

/// Zakres liczb całkowitych z planu, np. „8-10” powtórzeń albo samo „6”.
class IntRange {
  IntRange(this.min, this.max) {
    if (min < 1) {
      throw const ValidationException('Zakres musi zaczynać się od 1.');
    }
    if (max < min) {
      throw ValidationException('Błędny zakres: $min-$max.');
    }
  }

  IntRange.exactly(int value) : this(value, value);

  /// Czyta zapis używany w planach: „6” lub „8-10”.
  factory IntRange.parse(String text) {
    final match = _pattern.firstMatch(text.trim());
    if (match == null) {
      throw ValidationException('Nie rozumiem zakresu „$text”.');
    }
    final min = int.parse(match.group(1)!);
    final max = match.group(2);
    return IntRange(min, max == null ? min : int.parse(max));
  }

  // Najwyżej 4 cyfry: większe liczby to w planie na pewno literówka.
  static final _pattern = RegExp(r'^(\d{1,4})(?:\s*[-–]\s*(\d{1,4}))?$');

  final int min;
  final int max;

  @override
  bool operator ==(Object other) =>
      other is IntRange && other.min == min && other.max == max;

  @override
  int get hashCode => Object.hash(min, max);

  @override
  String toString() => min == max ? '$min' : '$min–$max';
}
