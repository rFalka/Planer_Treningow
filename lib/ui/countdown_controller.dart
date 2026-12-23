import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import '../domain/countdown.dart';
import 'signal.dart';
import 'signal_player.dart';

/// Łączy [Countdown] z ekranem: odświeża go w trakcie odliczania i daje sygnał
/// na koniec. W przygotowaniu gra też ostatnie trzy sekundy i start, bo
/// w pozycji zwykle nie widać telefonu.
///
/// Z [signalsEnding] trzy ostatnie sekundy słychać także w samym odliczaniu,
/// np. pod koniec AMRAP-u na czas.
class CountdownController extends ChangeNotifier {
  CountdownController(
    Duration total, {
    Duration preparation = Duration.zero,
    this.signalsEnding = false,
  }) : _countdown = Countdown(total, preparation: preparation, now: clock.now);

  static const _refreshInterval = Duration(milliseconds: 100);

  final bool signalsEnding;
  final Countdown _countdown;
  Timer? _timer;

  /// Pełne sekundy przygotowania przy ostatnim odświeżeniu; zero po starcie
  /// ćwiczenia.
  int _preparationSeconds = 0;

  /// Pełne sekundy do końca przy ostatnim odświeżeniu.
  int? _endingSeconds;

  Duration get total => _countdown.total;
  Duration get remaining => _countdown.remaining;
  double get fractionLeft => _countdown.fractionLeft;
  Duration get preparation => _countdown.preparation;
  Duration get preparationLeft => _countdown.preparationLeft;
  double get preparationFractionLeft => _countdown.preparationFractionLeft;
  bool get isPreparing => _countdown.isPreparing;
  bool get isRunning => _countdown.isRunning;
  bool get isFinished => _countdown.isFinished;
  bool get isUntouched => _countdown.isUntouched;

  /// Nowy czas na przygotowanie. Zakończone odliczanie wraca do początku,
  /// bo następne ma ruszyć już z nowym czasem.
  set preparation(Duration preparation) {
    if (preparation == _countdown.preparation) return;
    if (_countdown.isFinished) _countdown.reset();
    _countdown.preparation = preparation;
    notifyListeners();
  }

  void start() {
    _countdown.start();
    _preparationSeconds = _secondsLeft(_countdown.preparationLeft);
    _timer ??= Timer.periodic(_refreshInterval, (_) => _refresh());
    notifyListeners();
  }

  void pause() {
    _countdown.pause();
    _stopTimer();
    notifyListeners();
  }

  void reset() {
    _countdown.reset();
    _stopTimer();
    notifyListeners();
  }

  void skipPreparation() {
    _countdown.skipPreparation();
    _preparationSeconds = 0;
    _timer ??= Timer.periodic(_refreshInterval, (_) => _refresh());
    notifyListeners();
  }

  void extend(Duration by) {
    _countdown.extend(by);
    notifyListeners();
  }

  void _refresh() {
    if (_countdown.isFinished) {
      _stopTimer();
      unawaited(playSignal(Signal.end));
    } else {
      _signalPreparation();
      if (signalsEnding && !_countdown.isPreparing) _signalEnding();
    }
    notifyListeners();
  }

  void _signalEnding() {
    final seconds = _secondsLeft(_countdown.remaining);
    if (seconds == _endingSeconds) return;
    _endingSeconds = seconds;
    if (seconds >= 1 && seconds <= 3) unawaited(playSignal(Signal.tick));
  }

  void _signalPreparation() {
    final seconds = _secondsLeft(_countdown.preparationLeft);
    if (seconds == _preparationSeconds) return;
    _preparationSeconds = seconds;
    if (seconds == 0) {
      unawaited(playSignal(Signal.start));
    } else if (seconds <= 3) {
      unawaited(playSignal(Signal.tick));
    }
  }

  static int _secondsLeft(Duration left) => (left.inMilliseconds / 1000).ceil();

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _stopTimer();
    super.dispose();
  }
}
