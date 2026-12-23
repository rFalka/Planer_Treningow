import 'errors.dart';
import 'language.dart';
import 'text_cleaning.dart';

// Odczyt pól w takim zapisie, jaki stoi w planach PDF. Dzięki temu wartości
// można przepisywać do kreatora dosłownie albo je wklejać.

/// Czyta czas: „3 min”, „90 s”, „1 min 30 s”, „1.5 minutes”, „1:30”.
///
/// Sama liczba jest błędem, bo nie wiadomo, czy to minuty, czy sekundy.
Duration parseDuration(String text) {
  final normalized = text.trim().toLowerCase().replaceAll(',', '.');
  final clock = _clock.firstMatch(normalized);
  if (clock != null) {
    return Duration(
      minutes: int.parse(clock.group(1)!),
      seconds: int.parse(clock.group(2)!),
    );
  }
  final match = _duration.firstMatch(normalized);
  final minutes = match?.group(1);
  final seconds = match?.group(2);
  if (minutes == null && seconds == null) {
    throw ValidationException(
      tr(
        'Nie rozumiem czasu „$text”. Wpisz np. 3 min albo 90 s.',
        'Cannot read the time “$text”. Enter e.g. 3 min or 90 s.',
      ),
    );
  }
  return Duration(
    seconds:
        (double.parse(minutes ?? '0') * 60).round() + int.parse(seconds ?? '0'),
  );
}

final _clock = RegExp(r'^(\d{1,3}):([0-5]\d)$');
final _duration = RegExp(
  r'^(?:(\d{1,3}(?:\.\d+)?)\s*(?:minutes?|minut[ay]?|min\.?|m))?\s*'
  r'(?:(\d{1,4})\s*(?:seconds?|sekund[ay]?|sek\.?|sec\.?|s))?$',
);

/// Przerwa po serii i, w ćwiczeniu jednostronnym, przy zmianie strony.
typedef RestTimes = ({Duration rest, Duration? sideRest});

/// Czyta kolumnę „Rest” z planu: „2 min” albo „1 minute between arms,
/// 2 minutes between exercises”.
RestTimes parseRest(String text) {
  var rest = Duration.zero;
  Duration? sideRest;
  // Przecinek bez spacji to ułamek: „1,5 min”.
  for (final part in text.split(RegExp(r',\s+|;'))) {
    final sides = _betweenSides.firstMatch(part);
    if (sides != null) {
      sideRest = parseDuration(sides.group(1)!);
    } else {
      rest = parseDuration(part.replaceFirst(_betweenSets, ''));
    }
  }
  return (rest: rest, sideRest: sideRest);
}

final _betweenSides = RegExp(
  r'^(.*?)\s+(?:between (?:arms|sides|legs)|między stronami)\s*$',
  caseSensitive: false,
);
final _betweenSets = RegExp(
  r'\s+(?:between (?:exercises|sets)|after\b.*|między (?:ćwiczeniami|seriami))'
  r'\s*$',
  caseSensitive: false,
);

/// Czyta RIR/SIR: „2-2-1” (osobno dla każdej serii), „2” (dla wszystkich)
/// albo pusty tekst (brak celu).
List<int> parseReserve(String text) => parseReservePlan(text).targets;

/// RIR/SIR z zaznaczonymi seriami AMRAP.
typedef ReservePlan = ({List<int> targets, Set<int> amrap});

/// Odczytuje RIR/SIR, np. „2-2-1”; „A” (albo „AMRAP”) oznacza serię do
/// upadku, która ma RIR 0.
ReservePlan parseReservePlan(String text) {
  final normalized = text.replaceAll('~', '').trim();
  if (normalized.isEmpty || normalized == '-') {
    return (targets: const [], amrap: const {});
  }
  final targets = <int>[];
  final amrap = <int>{};
  for (final part in normalized.split(RegExp(r'\s*[-–,/\s]\s*'))) {
    if (RegExp(r'^(a|amrap)$', caseSensitive: false).hasMatch(part)) {
      amrap.add(targets.length);
      targets.add(0);
      continue;
    }
    targets.add(
      int.tryParse(part) ??
          (throw ValidationException(
            tr(
              'Nie rozumiem RIR/SIR „$text”. Wpisz np. 2-2-1, 2 albo 2-2-A.',
              'Cannot read the RIR/SIR “$text”. Enter e.g. 2-2-1, 2 or '
                  '2-2-A.',
            ),
          )),
    );
  }
  return (targets: targets, amrap: amrap);
}

/// Rozpisuje na wszystkie serie RIR podany dwiema liczbami, jedną dla
/// ciężkich serii i jedną dla lżejszych, np. „1-3”. Inny zapis zostaje bez
/// zmian.
ReservePlan spreadReserve(
  ReservePlan plan, {
  required int topSets,
  required int sets,
}) {
  if (plan.targets.length != 2) return plan;
  int sourceOf(int set) => set < topSets ? 0 : 1;
  return (
    targets: [for (var set = 0; set < sets; set++) plan.targets[sourceOf(set)]],
    amrap: {
      for (var set = 0; set < sets; set++)
        if (plan.amrap.contains(sourceOf(set))) set,
    },
  );
}

/// Czyta liczbę serii albo długości, od 1 do 99.
int parseCount(String text) {
  final count = int.tryParse(text.trim());
  if (count == null || count < 1 || count > 99) {
    throw ValidationException(
      tr('Podaj liczbę od 1 do 99.', 'Enter a number from 1 to 99.'),
    );
  }
  return count;
}

/// Dzieli uwagi na osobne punkty.
///
/// Tekst wklejony z PDF ma wiersze złamane w środku zdania, a nowy punkt
/// zaczyna się od myślnika. Wiersz bez myślnika jest wtedy dalszym ciągiem
/// poprzedniego. Gdy myślników nie ma wcale, każdy wiersz to osobny punkt.
List<String> parseNotes(String text) {
  final lines = [
    for (final line in cleanText(text).split('\n'))
      if (line.trim().isNotEmpty) line.trim(),
  ];
  final hasBullets = lines.any(_bullet.hasMatch);
  final notes = <String>[];
  for (final line in lines) {
    if (hasBullets && !_bullet.hasMatch(line) && notes.isNotEmpty) {
      notes.last = '${notes.last} $line';
    } else {
      notes.add(line.replaceFirst(_bullet, ''));
    }
  }
  return [
    for (final note in notes)
      if (note.isNotEmpty) note,
  ];
}

final _bullet = RegExp(r'^[-–•]\s*');
