import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'browser.dart';

const _channel = MethodChannel('planer_treningow/signal');

/// Krótki dźwięk i wibracja na koniec odliczania.
///
/// Na Androidzie Flutter nie odtwarza dźwięków systemowych, dlatego robi to
/// kod natywny w `MainActivity.kt`. W przeglądarce dźwięk powstaje w Web
/// Audio, opis ograniczeń iPhone'a jest przy [playBrowserSignal].
Future<void> playEndSignal() async {
  if (kIsWeb) return playBrowserSignal();
  if (defaultTargetPlatform == TargetPlatform.android) {
    try {
      return await _channel.invokeMethod<void>('play');
    } on MissingPluginException {
      // Bez kodu natywnego zostaje sygnał Fluttera poniżej.
    }
  }
  await SystemSound.play(SystemSoundType.alert);
  await HapticFeedback.vibrate();
}
