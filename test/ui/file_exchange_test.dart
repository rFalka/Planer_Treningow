import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/ui/file_exchange.dart';

Matcher _message(String text) => throwsA(
  isA<StorageException>().having((error) => error.message, 'message', text),
);

void main() {
  for (final error in <Exception>[
    PlatformException(code: 'brak'),
    // Tak kończy się próba otwarcia okna w Linuksie bez usługi okien plików.
    const SocketException('Brak połączenia z usługą okien'),
  ]) {
    test('błąd systemu (${error.runtimeType}) daje komunikat', () {
      expect(
        guardFileDialog<void>(() async => throw error),
        _message('Nie udało się otworzyć okna wyboru pliku.'),
      );
    });
  }

  test('nieczytelny plik daje własny komunikat', () {
    expect(
      guardFileDialog<void>(
        () async => throw const FileSystemException('Brak dostępu'),
      ),
      _message('Nie udało się odczytać pliku.'),
    );
  });
}
