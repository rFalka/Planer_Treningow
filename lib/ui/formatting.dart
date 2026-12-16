/// Czas na tarczy odliczania, np. „1:05”.
///
/// Zaokrągla w górę, żeby zero pojawiło się dopiero na koniec odliczania.
String formatClock(Duration duration) {
  final seconds = (duration.inMilliseconds / 1000).ceil();
  return '${seconds ~/ 60}:${_twoDigits(seconds % 60)}';
}

/// Data i godzina po polsku, np. „15.12.2026, 18:05”.
String formatDateTime(DateTime date) =>
    '${_twoDigits(date.day)}.${_twoDigits(date.month)}.${date.year}, '
    '${date.hour}:${_twoDigits(date.minute)}';

/// Tekst, którego nie wolno złamać na końcu wiersza, np. „przerwa 2 min”.
String noBreak(String text) => text.replaceAll(' ', '\u00A0');

String _twoDigits(int value) => value.toString().padLeft(2, '0');
