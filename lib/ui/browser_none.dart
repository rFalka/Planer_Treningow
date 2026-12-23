import 'dart:typed_data';

import 'signal.dart';

// Odpowiedniki funkcji z `browser_web.dart` poza przeglądarką. Opisy są tam.

bool get runsFromHomeScreen => false;

bool get isAppleTouchDevice => false;

bool get installHintDismissed => true;

void dismissInstallHint() {}

Future<void> keepBrowserScreenOn(bool keepOn) async {}

void setBrowserLanguage(String code) {}

void prepareBrowserSignal() {}

Future<void> playBrowserSignal(Signal signal) async {}

bool get browserCanShareText => false;

bool get browserSharesFiles => false;

Future<bool> saveBrowserFile(
  String fileName,
  Uint8List bytes, {
  required String mimeType,
}) async => false;
