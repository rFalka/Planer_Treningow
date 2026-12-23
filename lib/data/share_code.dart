import 'dart:convert';

import 'package:archive/archive.dart';

import '../domain/errors.dart';
import '../domain/language.dart';
import 'json_fields.dart';

/// Kod z danymi do wysłania komunikatorem, np. „PLANER1.eNqV….”.
///
/// Ma postać: znacznik rodzaju, wersja formatu, kropka, JSON skompresowany
/// zlibem w base64url i kropka. Kropka na końcu pozwala odróżnić ucięty kod
/// od całego, a suma kontrolna zliba wykrywa zmienione znaki.
///
/// Klasa bazowa zna sam format. Klasy pochodne mówią, co kod zawiera i jak
/// nazwać błąd, więc plan i wyniki czyta ten sam sprawdzony kod.
abstract class ShareCode<T> {
  const ShareCode();

  static const _end = '.';

  /// Znacznik na początku kodu, wielkimi literami.
  String get marker;

  /// Najnowsza wersja formatu, którą zna ta aplikacja.
  int get version;

  /// Najstarsza wersja, która wystarczy na [content]. Kod bez nowości
  /// przeczyta wtedy także starsza aplikacja.
  int versionFor(T content) => version;

  /// Komunikat, gdy w tekście nie ma takiego kodu.
  String get missingMessage;

  /// Komunikat, gdy kod jest ucięty albo zmieniony.
  String get incompleteMessage;

  Map<String, Object?> toJson(T content);
  T fromFields(JsonFields fields);

  RegExp get _pattern => RegExp('$marker(\\d+)\\.');

  /// Błąd, gdy ktoś wkleił kilka wiadomości naraz. Wczytanie samej pierwszej
  /// po cichu pominęłoby pozostałe.
  static StorageException get severalCodes => StorageException(
    tr(
      'W tym tekście jest kilka kodów. Wklej każdą wiadomość osobno.',
      'There are several codes in this text. Paste each message '
          'separately.',
    ),
  );

  /// Czy w [text] jest kod tego rodzaju.
  bool isIn(String text) => _pattern.hasMatch(text);

  String encode(T content) {
    final compressed = const ZLibEncoder().encodeBytes(
      utf8.encode(jsonEncode(toJson(content))),
      level: 9,
    );
    final data = base64Url.encode(compressed).replaceAll('=', '');
    return '$marker${versionFor(content)}.$data$_end';
  }

  /// Odczytuje kod z dowolnego tekstu, np. z całej wklejonej wiadomości.
  /// Komunikatory potrafią łamać długi kod na wiersze, więc odstępy w kodzie
  /// się pomija.
  T decode(String text) {
    final matches = _pattern.allMatches(text).toList();
    if (matches.isEmpty) throw StorageException(missingMessage);
    if (matches.length > 1) throw severalCodes;
    final match = matches.single;
    // Liczba, która nie mieści się w `int`, też nie jest znaną wersją.
    final found = int.tryParse(match.group(1)!);
    if (found == null || found > version) {
      throw StorageException(
        tr(
          'Kod pochodzi z nowszej wersji aplikacji. Zaktualizuj Planer '
              'Treningów i wklej go jeszcze raz.',
          'This code comes from a newer version of the app. Update '
              'Planer Treningów and paste it again.',
        ),
      );
    }
    final rest = text.substring(match.end).replaceAll(RegExp(r'\s'), '');
    final end = rest.indexOf(_end);
    if (end <= 0) throw StorageException(incompleteMessage);
    final data = rest.substring(0, end);
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(data)) {
      throw StorageException(incompleteMessage);
    }

    final Object? json;
    try {
      final bytes = const ZLibDecoder().decodeBytes(
        base64Url.decode(base64Url.normalize(data)),
        verify: true,
        throwOnError: true,
      );
      json = jsonDecode(utf8.decode(bytes));
    } on Exception catch (error) {
      throw StorageException(incompleteMessage, cause: error);
    }
    return fromFields(JsonFields.of(json));
  }
}
