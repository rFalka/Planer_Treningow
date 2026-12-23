import 'package:clock/clock.dart';

import '../domain/language.dart';
import '../domain/training_week.dart';

export '../domain/formatting.dart'
    show countOf, formatNumber, formatWeekCount, nounFor;

/// Czas na tarczy odliczania, np. „1:05”.
///
/// Zaokrągla w górę, żeby zero pojawiło się dopiero na koniec odliczania.
String formatClock(Duration duration) {
  final seconds = (duration.inMilliseconds / 1000).ceil();
  return '${seconds ~/ 60}:${_twoDigits(seconds % 60)}';
}

/// Data i godzina: „15.12.2026, 18:05”, a po angielsku „15 Dec 2026, 18:05”,
/// bo same liczby Amerykanin przeczyta w innej kolejności.
String formatDateTime(DateTime date) {
  final day = tr(
    '${_twoDigits(date.day)}.${_twoDigits(date.month)}.${date.year}',
    '${date.day} ${_months[date.month - 1]} ${date.year}',
  );
  return '$day, ${date.hour}:${_twoDigits(date.minute)}';
}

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

/// Tekst, którego nie wolno złamać na końcu wiersza, np. „przerwa 2 min”.
String noBreak(String text) => text.replaceAll(' ', '\u00A0');

/// Pozycje rozdzielone kropkami, w których wiersz łamie się tylko między
/// nimi: „53 min · RPE 9” nigdy nie zostawi samej dziewiątki.
String keepItems(String text) => text.split(' · ').map(noBreak).join(' · ');

String _twoDigits(int value) => value.toString().padLeft(2, '0');
