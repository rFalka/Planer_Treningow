import 'package:clock/clock.dart';

import '../domain/language.dart';
import '../domain/training_week.dart';

export '../domain/formatting.dart'
    show countOf, formatNumber, formatWeekCount, nounFor;

/// Czas na tarczy odliczania, np. „1:05”, a od 100 minut z godzinami, np.
/// „10:47:03”.
///
/// Zaokrągla w górę, żeby zero pojawiło się dopiero na koniec odliczania.
/// Przy [hasHours] godziny są zawsze, np. „0:42:46”.
String formatClock(Duration duration, {bool hasHours = false}) {
  final seconds = (duration.inMilliseconds / 1000).ceil();
  final minutes = seconds ~/ 60;
  return [
    if (minutes < 100 && !hasHours)
      '$minutes'
    else ...[
      '${minutes ~/ 60}',
      _twoDigits(minutes % 60),
    ],
    _twoDigits(seconds % 60),
  ].join(':');
}

/// Czasy z jednej kolumny w takim samym zapisie: gdy choć jeden ma godziny,
/// mają je wszystkie, bo 76:31 pod 2:06:40 trudno porównać.
List<String> formatClocks(Iterable<Duration> times) {
  final hasHours = times.any((time) => time.inMinutes >= 100);
  return [for (final time in times) formatClock(time, hasHours: hasHours)];
}

/// Różnica czasów ze znakiem, np. „+4:09” albo „−1:00”.
String formatSignedClock(Duration change) => change == Duration.zero
    ? '0:00'
    : change.isNegative
    ? '−${formatClock(-change)}'
    : '+${formatClock(change)}';

/// Data i godzina: „15.12.2026, 18:05”, a po angielsku „15 Dec 2026, 18:05”,
/// bo same liczby Amerykanin przeczyta w innej kolejności.
String formatDateTime(DateTime date) {
  final day = tr(
    '${_twoDigits(date.day)}.${_twoDigits(date.month)}.${date.year}',
    '${date.day} ${_months[date.month - 1]} ${date.year}',
  );
  return '$day, ${formatHour(date)}';
}

/// Sama godzina, np. „18:05”.
String formatHour(DateTime date) => '${date.hour}:${_twoDigits(date.minute)}';

/// Krótka data, np. „15 gru”, a z innego roku „15 gru 2025”.
String formatShortDate(DateTime date, {DateTime? today}) {
  final year = (today ?? clock.now()).year;
  final text = '${date.day} ${_months[date.month - 1]}';
  return date.year == year ? text : '$text ${date.year}';
}

/// Daty tygodnia, np. „14–20 gru” albo „28 gru – 3 sty”.
String formatWeek(TrainingWeek week) => formatWeeks(week, week);

/// Daty kilku tygodni, od poniedziałku pierwszego do niedzieli ostatniego.
String formatWeeks(TrainingWeek first, TrainingWeek last) {
  final (from, to) = (first.monday, last.sunday);
  return from.month == to.month && from.year == to.year
      ? '${from.day}–${formatShortDate(to)}'
      : '${formatShortDate(from)} – ${formatShortDate(to)}';
}

/// Za ile dni jest test: „dziś”, „jutro” albo „za 5 dni”.
String formatDaysLeft(int days) => switch (days) {
  0 => tr('dziś', 'today'),
  1 => tr('jutro', 'tomorrow'),
  _ => tr('za $days dni', 'in $days days'),
};

List<String> get _months => tr(
  'sty lut mar kwi maj cze lip sie wrz paź lis gru',
  'Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec',
).split(' ');

/// Różnica ze znakiem, np. „+14” albo „−3”.
String formatSigned(int change) => change > 0
    ? '+$change'
    : change < 0
    ? '−${-change}'
    : '0';

/// Tekst, którego nie wolno złamać na końcu wiersza, np. „przerwa 2 min”.
String noBreak(String text) => _keepRanges(text.replaceAll(' ', '\u00A0'));

/// Zakres, np. „6–8”, którego wiersz nie łamie po kresce. Niewidoczny znak
/// łączący jest w czcionce aplikacji.
String _keepRanges(String text) =>
    text.replaceAllMapped(_range, (match) => '${match[1]}–\u2060');

final _range = RegExp(r'(\d)–(?=\d)');

/// Pozycje rozdzielone kropkami, w których wiersz łamie się tylko między
/// nimi: „53 min · RPE 9” nigdy nie zostawi samej dziewiątki.
String keepItems(String text) => text.split(' · ').map(noBreak).join(' · ');

/// Tekst, w którym wiersz nie łamie się między liczbą a tym, czego dotyczy:
/// „4 × 3–5”, „95 kg”, „2 min Z1”, „70% HRmax”, „RIR 2” ani „co 1 min”.
String keepUnits(String text) =>
    _keepRanges(text)
        .replaceAllMapped(_product, (match) => '${match[1]}\u00A0×\u00A0')
        .replaceAllMapped(_unit, (match) => '${match[1]}\u00A0')
        .replaceAllMapped(_zoned, (match) => '${match[1]}\u00A0')
        .replaceAllMapped(_leadIn, (match) => '${match[1]}\u00A0');

/// „2” z zapisu „P: 3, L: 2 × 8 powt.” należy do stron, a nie do powtórzeń.
final _product = RegExp(r'(?<!: )\b(\d+) × (?=\d)');
final _unit = RegExp(
  r'(\d%?) (?=(?:min|s|m|km|kg|powt|reps?|zrzuty?|drops?|HRmax|FTP)\b)',
);
final _zoned = RegExp(r'\b(min|s|m|km) (?=Z\d)');
final _leadIn = RegExp(r'\b(RIR|SIR|RPE|w|co|in|every) (?=\d)');

String _twoDigits(int value) => value.toString().padLeft(2, '0');
