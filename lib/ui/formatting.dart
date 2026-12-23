import 'package:clock/clock.dart';

import '../domain/language.dart';
import '../domain/training_week.dart';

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

/// Liczba z rzeczownikiem w dobrej formie, np. „1 trening”, „3 treningi”,
/// „5 treningów”. Po angielsku [few] i [many] są takie same.
String countOf(int count, String one, String few, String many) {
  final tens = count % 100;
  final units = count % 10;
  final word = count == 1
      ? one
      : units >= 2 && units <= 4 && (tens < 12 || tens > 14)
      ? few
      : many;
  return '$count $word';
}

/// Tekst, którego nie wolno złamać na końcu wiersza, np. „przerwa 2 min”.
String noBreak(String text) => text.replaceAll(' ', '\u00A0');

String _twoDigits(int value) => value.toString().padLeft(2, '0');
