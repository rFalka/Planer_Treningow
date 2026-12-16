import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('planer_treningow/signal');

/// Krótki dźwięk i wibracja na koniec odliczania.
///
/// Na Androidzie Flutter nie odtwarza dźwięków systemowych, dlatego robi to
/// kod natywny w `MainActivity.kt`.
Future<void> playEndSignal() async {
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
