import 'dart:async';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Wczytuje prawdziwą czcionkę aplikacji. Domyślna czcionka testowa ma
/// kwadratowe znaki, więc napisy byłyby w testach dwa razy szersze. Ustawia
/// też polski język telefonu.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // Testy opisują polską wersję, a telefon testowy jest po angielsku.
  TestWidgetsFlutterBinding.ensureInitialized()
      .platformDispatcher
      .localeTestValue = const Locale(
    'pl',
  );
  final font = FontLoader('Inter')
    ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
  await font.load();
  await testMain();
}
