@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/ui/browser.dart';
import 'package:planer_treningow/ui/signal.dart';
import 'package:web/web.dart' as web;

@JS('eval')
external JSAny? _eval(String code);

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

  test('dwie prośby naraz nie zostawiają blokady po treningu', () async {
    // Atrapa zamiast Wake Lock: odpowiada z opóźnieniem i liczy blokady.
    _eval('''
      window.testLocks = [];
      Object.defineProperty(navigator, 'wakeLock', {
        configurable: true,
        value: {
          request: () => new Promise((done) => setTimeout(() => {
            const lock = {
              released: false,
              release() { this.released = true; return Promise.resolve(); },
            };
            window.testLocks.push(lock);
            done(lock);
          }, 50)),
        },
      });
    ''');
    addTearDown(() => _eval('delete navigator.wakeLock'));
    int count(String filter) =>
        (_eval('window.testLocks.filter($filter).length')! as JSNumber)
            .toDartInt;

    final starting = keepBrowserScreenOn(true);
    web.document.dispatchEvent(web.Event('pointerup'));
    await starting;
    expect(count('(lock) => !lock.released'), 1);

    await keepBrowserScreenOn(false);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(count('(lock) => !lock.released'), 0);
  });

  test('sygnał bez wcześniejszego dotknięcia nie rzuca błędu', () async {
    prepareBrowserSignal();
    for (final signal in Signal.values) {
      await playBrowserSignal(signal);
    }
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
