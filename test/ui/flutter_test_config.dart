import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Wczytuje prawdziwą czcionkę aplikacji. Domyślna czcionka testowa ma
/// kwadratowe znaki, więc napisy byłyby w testach dwa razy szersze.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final font = FontLoader('Inter')
    ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
  await font.load();
  await testMain();
}
