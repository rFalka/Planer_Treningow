import '../errors.dart';
import '../int_range.dart';
import '../language.dart';
import '../plan_notation.dart';

// Zapis liczb technik specjalistycznych w kreatorze, taki jak w planach:
// „2-2-2”, „4 x 3-5”, „3 x 4-6 s”.

/// Liczba powtórzeń części i ich zakres, np. 4 mini-serie po 3–5 powtórzeń.
typedef RepeatedRange = ({int count, IntRange range});

/// Czyta mini-serie klastra: „2-2-2”, „2+2+2”, „3-2-1” albo „3 x 2”.
List<int> parseMiniSets(String text) {
  final normalized = text.trim();
  if (_repeated.firstMatch(normalized) case final match?) {
    final count = int.parse(match.group(1)!);
    final reps = int.tryParse(match.group(2)!.trim());
    if (reps != null) return List.filled(count, reps);
  }
  final reps = [
    for (final part in normalized.split(RegExp(r'\s*[-–+,/\s]\s*')))
      int.tryParse(part),
  ];
  if (reps.contains(null)) {
    throw ValidationException(
      tr(
        'Nie rozumiem mini-serii „$text”. Wpisz np. 2-2-2 albo 3 x 2.',
        'Cannot read the mini-sets “$text”. Enter e.g. 2-2-2 or 3 x 2.',
      ),
    );
  }
  return reps.nonNulls.toList();
}

/// Czyta powtórzony zakres: „4 x 3-5” albo z sekundami „3 x 4-6 s”.
RepeatedRange parseRepeated(String text) {
  final match = _repeated.firstMatch(text.trim());
  if (match == null) {
    throw ValidationException(
      tr(
        'Nie rozumiem „$text”. Wpisz np. 3 x 4-6.',
        'Cannot read “$text”. Enter e.g. 3 x 4-6.',
      ),
    );
  }
  return (
    count: int.parse(match.group(1)!),
    range: IntRange.parse(match.group(2)!.replaceFirst(_seconds, '')),
  );
}

final _repeated = RegExp(r'^(\d{1,3})\s*[x×*]\s*(.+)$', caseSensitive: false);
final _seconds = RegExp(r'\s*(?:s|sek|sec|sekund|seconds)\.?$');

/// Czyta czas techniki. Sama liczba to sekundy, bo podpis pola to mówi;
/// poza tym obowiązuje zapis z planu, np. „1 min”.
Duration parseSeconds(String text) => switch (int.tryParse(text.trim())) {
  final seconds? when seconds < 10000 => Duration(seconds: seconds),
  _ => parseDuration(text),
};

/// Czyta procent, np. „20” albo „12,5 %”, i zwraca ułamek.
double parsePercent(String text) {
  final number = double.tryParse(
    text.replaceFirst('%', '').trim().replaceFirst(',', '.'),
  );
  if (number == null) {
    throw ValidationException(
      tr(
        'Nie rozumiem procentu „$text”. Wpisz np. 20.',
        'Cannot read the percentage “$text”. Enter e.g. 20.',
      ),
    );
  }
  // Zaokrąglenie usuwa ogon dzielenia: 12,5% to dokładnie 0,125.
  return (number * 1000).round() / 100000;
}

/// Czyta liczbę całkowitą, np. rund albo zrzutów.
int parseWhole(String text) =>
    int.tryParse(text.trim()) ??
    (throw ValidationException(
      tr('Wpisz liczbę całkowitą.', 'Enter a whole number.'),
    ));
