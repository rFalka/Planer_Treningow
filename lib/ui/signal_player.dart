import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'browser.dart';
import 'signal.dart';

const _channel = MethodChannel('planer_treningow/signal');

/// Odtwarza krótki dźwięk, a przy starcie i na koniec także wibrację.
///
/// Na Androidzie Flutter nie odtwarza dźwięków systemowych, dlatego robi to
/// kod natywny w `MainActivity.kt`. W przeglądarce dźwięk powstaje w Web
/// Audio, opis ograniczeń iPhone'a jest przy [playBrowserSignal].
Future<void> playSignal(Signal signal) async {
  if (kIsWeb) return playBrowserSignal(signal);
  if (defaultTargetPlatform == TargetPlatform.android) {
    try {
      return await _channel.invokeMethod<void>(signal.name);
    } on MissingPluginException {
      // Bez kodu natywnego zostaje sygnał Fluttera poniżej.
    }
  }
  if (signal == Signal.tick) return SystemSound.play(SystemSoundType.click);
  await SystemSound.play(SystemSoundType.alert);
  await HapticFeedback.vibrate();
}
