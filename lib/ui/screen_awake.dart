import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'browser.dart';

const _channel = MethodChannel('planer_treningow/screen');

/// Nie pozwala telefonowi wygasić ekranu, dopóki [keepOn] jest włączone.
///
/// Działa na Androidzie, przez kod natywny w `MainActivity.kt`, i w
/// przeglądarce, przez Screen Wake Lock. Na komputerze nic nie robi.
Future<void> keepScreenOn(bool keepOn) async {
  if (kIsWeb) return keepBrowserScreenOn(keepOn);
  if (defaultTargetPlatform != TargetPlatform.android) return;
  try {
    await _channel.invokeMethod<void>('keepOn', keepOn);
  } on MissingPluginException {
    // Brak kodu natywnego, np. w testach: ekran zachowuje się jak zwykle.
  }
}
