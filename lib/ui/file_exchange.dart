import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:share_plus/share_plus.dart';

import '../domain/errors.dart';
import '../domain/language.dart';
import 'browser.dart';
import 'text_sharing.dart' show isPhone;

/// Zapis i odczyt plików wskazanych przez użytkownika w oknie systemu.
abstract interface class FileExchange {
  /// Zapisuje plik; `false`, gdy użytkownik zrezygnował.
  Future<bool> save(String fileName, Uint8List bytes);

  /// Czy [sendImage] otwiera okno „Udostępnij”, np. z WhatsAppem. Na
  /// komputerze zostaje zapis na dysku.
  bool get canSend;

  /// Wysyła albo zapisuje obraz PNG; `false`, gdy użytkownik zrezygnował.
  Future<bool> sendImage(String fileName, Uint8List png);

  /// Zawartość pliku wybranego w oknie z tytułem [title]; `null`, gdy
  /// użytkownik zrezygnował.
  Future<Uint8List?> open({required String title});

  /// Zawartość wszystkich plików wybranych naraz; pusta lista, gdy użytkownik
  /// zrezygnował.
  Future<List<Uint8List>> openAll({required String title});
}

/// Udostępnia [FileExchange] wszystkim ekranom, także podsumowaniu po
/// treningu, bez przekazywania go przez ekran treningu.
class FilesScope extends InheritedWidget {
  const FilesScope({super.key, required this.files, required super.child});

  final FileExchange files;

  static FileExchange of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FilesScope>()!.files;

  @override
  bool updateShouldNotify(FilesScope old) => files != old.files;
}

/// Okna systemowe: na Androidzie wybór miejsca, np. Pobrane albo Dysk Google,
/// a na komputerze zwykłe okno zapisu i otwarcia pliku. W przeglądarce zapis
/// to okno „Udostępnij” na telefonie albo pobranie pliku na komputerze.
class PickerFileExchange implements FileExchange {
  const PickerFileExchange();

  /// Kopie i pliki z zegarka są dużo mniejsze. Większy plik, np. film wybrany
  /// przez pomyłkę, mógłby zająć całą pamięć telefonu.
  static const _maxBytes = 50 * 1024 * 1024;

  @override
  Future<bool> save(String fileName, Uint8List bytes) => _save(
    fileName,
    bytes,
    mimeType: 'application/json',
    title: tr('Zapisz kopię', 'Save backup'),
  );

  Future<bool> _save(
    String fileName,
    Uint8List bytes, {
    required String mimeType,
    required String title,
  }) => guardFileDialog(
    () async => kIsWeb
        ? await saveBrowserFile(fileName, bytes, mimeType: mimeType)
        : await FilePicker.saveFile(
                fileName: fileName,
                bytes: bytes,
                mimeType: mimeType,
                dialogTitle: title,
              ) !=
              null,
  );

  @override
  bool get canSend => kIsWeb ? browserSharesFiles : isPhone;

  @override
  Future<bool> sendImage(String fileName, Uint8List png) async {
    const mimeType = 'image/png';
    if (kIsWeb || !isPhone) {
      return _save(
        fileName,
        png,
        mimeType: mimeType,
        title: tr('Zapisz obraz', 'Save image'),
      );
    }
    final result = await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(png, mimeType: mimeType)],
        fileNameOverrides: [fileName],
      ),
    );
    return result.status != ShareResultStatus.dismissed;
  }

  @override
  Future<Uint8List?> open({required String title}) => guardFileDialog(() async {
    final file = await FilePicker.pickFile(dialogTitle: title);
    return file == null ? null : await _contentOf(file);
  });

  @override
  Future<List<Uint8List>> openAll({required String title}) => guardFileDialog(
    () async => [
      for (final file in await FilePicker.pickFiles(dialogTitle: title))
        await _contentOf(file),
    ],
  );

  static Future<Uint8List> _contentOf(PlatformFile file) async {
    if ((await file.length() ?? 0) > _maxBytes) {
      throw StorageException(
        tr('Ten plik jest za duży.', 'This file is too large.'),
      );
    }
    return file.readAsBytes();
  }
}

/// Błędy systemu zamienia na komunikat, który da się pokazać.
@visibleForTesting
Future<T> guardFileDialog<T>(Future<T> Function() action) async {
  try {
    return await action();
  } on AppException {
    rethrow;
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
