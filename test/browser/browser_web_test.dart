@TestOn('browser')
library;

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/ui/browser.dart';

/// Funkcje przeglądarki w Chrome bez okna: sprawdzają, że wywołania
/// JavaScriptu nie rzucają błędów tam, gdzie funkcji brakuje.
/// Uruchamiane poleceniem `flutter test --platform chrome test/browser`.
void main() {
  test('Chrome na komputerze to nie iPhone z ekranu początkowego', () {
    expect(isAppleTouchDevice, isFalse);
    expect(runsFromHomeScreen, isFalse);
  });

  test('schowana wskazówka zostaje schowana', () {
    dismissInstallHint();
    expect(installHintDismissed, isTrue);
  });

  test('blokada wygaszania włącza się i wyłącza bez błędu', () async {
    await keepBrowserScreenOn(true);
    await keepBrowserScreenOn(false);
  });

  test('sygnał bez wcześniejszego dotknięcia nie rzuca błędu', () async {
    prepareBrowserSignal();
    await playBrowserSignal();
  });

  test('Chrome na Linuksie nie ma okna Udostępnij, zostaje schowek', () {
    expect(browserCanShareText, isFalse);
  });

  test('kopia bez okna Udostępnij pobiera się jako plik', () async {
    final saved = await saveBrowserFile(
      'kopia.json',
      Uint8List.fromList('{}'.codeUnits),
      mimeType: 'application/json',
    );
    expect(saved, isTrue);
  });
}
