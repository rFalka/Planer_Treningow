import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'browser.dart';

/// Schowek i systemowe „Udostępnij”. Osobny interfejs pozwala testom
/// podstawić atrapę.
abstract interface class TextSharing {
  /// Czy jest systemowe okno udostępniania, np. do WhatsAppa; na komputerze
  /// i w przeglądarce bez Web Share zostaje schowek.
  bool get canSend;

  Future<void> copy(String text);

  /// Tekst ze schowka; `null`, gdy schowek jest pusty.
  Future<String?> paste();

  /// Otwiera systemowe udostępnianie. Zwraca `false`, gdy użytkownik zamknął
  /// je bez wysłania.
  Future<bool> send(String text, {required String subject});
}

/// Czy to system telefonu, z własnym oknem „Udostępnij”.
bool get isPhone =>
    defaultTargetPlatform == TargetPlatform.android ||
    defaultTargetPlatform == TargetPlatform.iOS;

class SystemTextSharing implements TextSharing {
  const SystemTextSharing();

  @override
  bool get canSend => kIsWeb ? browserCanShareText : isPhone;

  @override
  Future<void> copy(String text) =>
      Clipboard.setData(ClipboardData(text: text));

  @override
  Future<String?> paste() async =>
      (await Clipboard.getData(Clipboard.kTextPlain))?.text;

  @override
  Future<bool> send(String text, {required String subject}) async {
    final result = await SharePlus.instance.share(
      ShareParams(text: text, subject: subject),
    );
    // Przeglądarka nie zawsze mówi, co się stało; wtedy zakłada się wysłanie.
    return result.status != ShareResultStatus.dismissed;
  }
}
