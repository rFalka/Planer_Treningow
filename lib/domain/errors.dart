/// Wspólna klasa bazowa błędów aplikacji.
///
/// Komunikat jest w języku aplikacji i nadaje się do pokazania użytkownikowi, dzięki
/// czemu interfejs może obsłużyć każdy błąd aplikacji w ten sam sposób.
/// Klasa jest `sealed`, więc pełna lista rodzajów błędów znajduje się tutaj.
sealed class AppException implements Exception {
  const AppException(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// Dane nie spełniają reguł, np. ujemny ciężar albo tempo „20x”.
final class ValidationException extends AppException {
  const ValidationException(super.message);
}

/// Operacja jest niedozwolona w obecnym stanie treningu, np. dopisanie serii
/// po jego zakończeniu.
final class SessionStateException extends AppException {
  const SessionStateException(super.message);
}

/// Nie udało się odczytać lub zapisać danych.
final class StorageException extends AppException {
  const StorageException(super.message, {this.cause});

  /// Pierwotny błąd, przydatny przy szukaniu przyczyny.
  final Object? cause;
}
