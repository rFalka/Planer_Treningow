import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../domain/errors.dart';
import '../domain/language.dart';
import 'browser.dart';

/// Zapis i odczyt plików wskazanych przez użytkownika w oknie systemu.
abstract interface class FileExchange {
  /// Zapisuje plik; `false`, gdy użytkownik zrezygnował.
  Future<bool> save(String fileName, Uint8List bytes);

  /// Zawartość wybranego pliku; `null`, gdy użytkownik zrezygnował.
  Future<Uint8List?> open();
}

/// Okna systemowe: na Androidzie wybór miejsca, np. Pobrane albo Dysk Google,
/// a na komputerze zwykłe okno zapisu i otwarcia pliku. W przeglądarce zapis
/// to okno „Udostępnij” na telefonie albo pobranie pliku na komputerze.
class PickerFileExchange implements FileExchange {
  const PickerFileExchange();

  @override
  Future<bool> save(String fileName, Uint8List bytes) => guardFileDialog(
    () async => kIsWeb
        ? await saveBrowserFile(fileName, bytes, mimeType: 'application/json')
        : await FilePicker.saveFile(
                fileName: fileName,
                bytes: bytes,
                mimeType: 'application/json',
                dialogTitle: tr('Zapisz kopię', 'Save backup'),
              ) !=
              null,
  );

  @override
  Future<Uint8List?> open() => guardFileDialog(() async {
    final file = await FilePicker.pickFile(
      dialogTitle: tr('Wczytaj kopię', 'Load backup'),
    );
    return file?.xFile.readAsBytes();
  });
}

/// Błędy systemu zamienia na komunikat, który da się pokazać.
@visibleForTesting
Future<T> guardFileDialog<T>(Future<T> Function() action) async {
  try {
    return await action();
  } on FileSystemException catch (error) {
    throw StorageException(
      tr('Nie udało się odczytać pliku.', 'Could not read the file.'),
      cause: error,
    );
  } on Exception catch (error) {
    // Np. PlatformException albo brak usługi okien plików w systemie.
    throw StorageException(
      tr(
        'Nie udało się otworzyć okna wyboru pliku.',
        'Could not open the file picker.',
      ),
      cause: error,
    );
  }
}
