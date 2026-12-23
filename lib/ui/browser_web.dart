import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'signal.dart';

// Funkcje przeglądarki. Każda sprawdza, czy przeglądarka ją ma, i bez niej
// po prostu nic nie robi: aplikacja działa dalej, tylko bez tej wygody.

web.Navigator get _navigator => web.window.navigator;

bool _has(JSObject object, String name) => object.has(name);

/// Czy aplikacja działa z ikony na ekranie początkowym, bez paska adresu.
bool get runsFromHomeScreen {
  if (web.window.matchMedia('(display-mode: standalone)').matches) return true;
  // Starsze Safari podaje to tylko w tej niestandardowej właściwości.
  final standalone = (_navigator as JSObject).getProperty<JSAny?>(
    'standalone'.toJS,
  );
  return standalone.isA<JSBoolean>() && (standalone! as JSBoolean).toDart;
}

/// Język strony. Bez zmiany przeglądarka proponowałaby tłumaczenie
/// angielskiej wersji, bo `index.html` jest po polsku.
void setBrowserLanguage(String code) =>
    web.document.documentElement?.setAttribute('lang', code);

/// iPhone albo iPad. iPad w Safari przedstawia się jako Mac, więc rozpoznaje
/// się go po ekranie dotykowym.
bool get isAppleTouchDevice {
  final agent = _navigator.userAgent;
  if (RegExp('iPhone|iPad|iPod').hasMatch(agent)) return true;
  return agent.contains('Macintosh') && _navigator.maxTouchPoints > 1;
}

/// Telefon albo tablet: palec zamiast myszy.
bool get _isTouchDevice => web.window.matchMedia('(pointer: coarse)').matches;

const _hintKey = 'planer-treningow.wskazowka-ekranu';

/// Czy użytkownik schował wskazówkę o dodaniu aplikacji do ekranu.
bool get installHintDismissed {
  try {
    return web.window.localStorage.getItem(_hintKey) != null;
  } catch (_) {
    return false;
  }
}

void dismissInstallHint() {
  try {
    web.window.localStorage.setItem(_hintKey, '1');
  } catch (_) {
    // Bez pamięci przeglądarki wskazówka wróci przy następnym otwarciu.
  }
}

// --- Ekran nie gaśnie ---------------------------------------------------

web.WakeLockSentinel? _wakeLock;
bool _wantsAwake = false;
bool _watchesReturn = false;

/// Prosi przeglądarkę, żeby nie wygaszała ekranu (Screen Wake Lock).
///
/// Przeglądarka zdejmuje blokadę, gdy karta znika z ekranu, więc po powrocie
/// trzeba poprosić ponownie. Safari czasem odmawia, póki użytkownik nie
/// dotknie ekranu, dlatego prośba idzie też przy każdym dotknięciu.
Future<void> keepBrowserScreenOn(bool keepOn) async {
  _wantsAwake = keepOn;
  if (keepOn) {
    _watchReturn();
    await _requestWakeLock();
  } else {
    await _releaseWakeLock();
  }
}

Future<void>? _pendingRequest;

/// Jedna prośba naraz. Dwie równoległe (powrót do karty i dotknięcie) dałyby
/// dwie blokady, a zdjęta byłaby tylko druga, więc ekran świeciłby także po
/// treningu.
Future<void> _requestWakeLock() => _pendingRequest ??= _askForWakeLock()
    .whenComplete(() => _pendingRequest = null);

Future<void> _askForWakeLock() async {
  final held = _wakeLock;
  if (!_wantsAwake || (held != null && !held.released)) return;
  if (web.document.visibilityState != 'visible') return;
  if (!_has(_navigator, 'wakeLock')) return;
  try {
    _wakeLock = await _navigator.wakeLock.request('screen').toDart;
    // Trening skończył się, zanim przeglądarka odpowiedziała.
    if (!_wantsAwake) await _releaseWakeLock();
  } catch (_) {
    // Odmowa, np. przy słabej baterii: ekran gaśnie jak zwykle.
  }
}

Future<void> _releaseWakeLock() async {
  final held = _wakeLock;
  _wakeLock = null;
  if (held == null || held.released) return;
  try {
    await held.release().toDart;
  } catch (_) {
    // Już zdjęta przez przeglądarkę.
  }
}

void _watchReturn() {
  if (_watchesReturn) return;
  _watchesReturn = true;
  void retry(web.Event _) => unawaited(_requestWakeLock());
  web.document.addEventListener('visibilitychange', retry.toJS);
  web.document.addEventListener(
    'pointerup',
    retry.toJS,
    web.AddEventListenerOptions(capture: true, passive: true),
  );
}

// --- Sygnały odliczania ------------------------------------------------

web.AudioContext? _audio;
bool _listensForTouch = false;

/// Przygotowuje dźwięk. Safari na iPhonie gra tylko z kontekstu dźwięku
/// uruchomionego w trakcie dotknięcia, więc kontekst powstaje przy pierwszym
/// dotknięciu ekranu, a koniec odliczania (bez dotknięcia) korzysta z niego.
void prepareBrowserSignal() {
  if (_listensForTouch) return;
  _listensForTouch = true;
  final options = web.AddEventListenerOptions(capture: true, passive: true);
  for (final type in ['pointerup', 'touchend', 'keydown']) {
    web.document.addEventListener(type, _unlockAudio.toJS, options);
  }
}

void _unlockAudio(web.Event _) {
  try {
    final audio = _audio ??= web.AudioContext();
    if (audio.state == 'running') return;
    unawaited(audio.resume().toDart.then((_) {}, onError: (_) {}));
    // Cicha próbka zagrana w trakcie dotknięcia odblokowuje dźwięk na iOS.
    final silence = audio.createBufferSource()
      ..buffer = audio.createBuffer(1, 1, 22050);
    silence.connect(audio.destination);
    silence.start();
  } catch (_) {
    // Przeglądarka bez Web Audio: zostaje sam obraz odliczania.
  }
}

/// Na koniec trzy krótkie piknięcia i wibracja, na start ćwiczenia jeden
/// długi dźwięk, a w ostatnich sekundach przygotowania pojedyncze ciche.
///
/// Dźwięk miesza się z muzyką ze słuchawek, nie zatrzymuje jej. iPhone
/// z przełącznikiem wyciszenia na „cicho” go nie zagra, a wibracji Safari
/// nie obsługuje wcale.
Future<void> playBrowserSignal(Signal signal) async {
  if (signal != Signal.tick) _vibrate();
  final audio = _audio;
  if (audio == null) return;
  try {
    if (audio.state != 'running') await audio.resume().toDart;
    final start = audio.currentTime + 0.02;
    switch (signal) {
      case Signal.tick:
        _beep(audio, start, frequency: 880, length: 0.09);
      case Signal.start:
        _beep(audio, start, frequency: 1320, length: 0.5);
      case Signal.end:
        for (var i = 0; i < 3; i++) {
          _beep(audio, start + i * 0.25, frequency: 1320, length: 0.13);
        }
    }
  } catch (_) {
    // Przeglądarka nie pozwoliła zagrać: zostaje obraz.
  }
}

void _beep(
  web.AudioContext audio,
  double start, {
  required double frequency,
  required double length,
}) {
  final tone = audio.createOscillator()..type = 'sine';
  tone.frequency.value = frequency;
  final volume = audio.createGain();
  // Łagodne wejście i wyjście, żeby dźwięk nie trzeszczał.
  volume.gain
    ..setValueAtTime(0.0001, start)
    ..exponentialRampToValueAtTime(0.6, start + 0.01)
    ..exponentialRampToValueAtTime(0.0001, start + length);
  tone.connect(volume);
  volume.connect(audio.destination);
  tone
    ..start(start)
    ..stop(start + length + 0.02);
}

void _vibrate() {
  if (!_has(_navigator, 'vibrate')) return;
  try {
    _navigator.vibrate([250.toJS, 120.toJS, 250.toJS].toJS);
  } catch (_) {
    // Brak wibracji w urządzeniu.
  }
}

// --- Udostępnianie i pliki ----------------------------------------------

/// Czy jest systemowe okno „Udostępnij” (Web Share), np. w Safari na
/// iPhonie albo w Chrome na Androidzie. Bez niego zostaje schowek.
bool get browserCanShareText {
  if (!_has(_navigator, 'share')) return false;
  if (!_has(_navigator, 'canShare')) return true;
  return _navigator.canShare(web.ShareData(text: 'Planer'));
}

/// Czy [saveBrowserFile] otworzy okno „Udostępnij”, a nie pobierze plik.
bool get browserSharesFiles => _isTouchDevice && _has(_navigator, 'canShare');

/// Zapisuje plik, np. kopię zapasową. `false`, gdy użytkownik zrezygnował.
///
/// Na telefonie otwiera okno „Udostępnij”, z którego na iPhonie wybiera się
/// „Zachowaj w Plikach”, AirDrop albo komunikator. Na komputerze, i gdy
/// przeglądarka nie udostępnia plików, plik zwyczajnie się pobiera.
Future<bool> saveBrowserFile(
  String fileName,
  Uint8List bytes, {
  required String mimeType,
}) async {
  if (browserSharesFiles) {
    final file = web.File(
      [bytes.toJS].toJS,
      fileName,
      web.FilePropertyBag(type: mimeType),
    );
    final data = web.ShareData(files: [file].toJS);
    if (_navigator.canShare(data)) {
      try {
        await _navigator.share(data).toDart;
        return true;
      } catch (error) {
        if (_errorName(error) == 'AbortError') return false;
        // Np. NotAllowedError: Safari uznał, że od dotknięcia minęło za dużo
        // czasu. Zostaje zwykłe pobranie.
      }
    }
  }
  _download(fileName, bytes, mimeType);
  return true;
}

void _download(String fileName, Uint8List bytes, String mimeType) {
  final url = web.URL.createObjectURL(
    web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: mimeType)),
  );
  final link = web.HTMLAnchorElement()
    ..href = url
    ..download = fileName;
  web.document.body?.append(link);
  link.click();
  link.remove();
  // Safari czyta plik spod adresu jeszcze chwilę po kliknięciu.
  Timer(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
}

String? _errorName(Object error) {
  try {
    return (error as web.DOMException).name;
  } catch (_) {
    final text = error.toString();
    return text.contains('AbortError') ? 'AbortError' : null;
  }
}
