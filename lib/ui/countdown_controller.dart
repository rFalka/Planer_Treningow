import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/countdown.dart';

/// Łączy [Countdown] z ekranem: odświeża go w trakcie odliczania i daje sygnał
/// na koniec.
class CountdownController extends ChangeNotifier {
  CountdownController(Duration total)
    : _countdown = Countdown(total, now: clock.now);

  static const _refreshInterval = Duration(milliseconds: 100);

  final Countdown _countdown;
  Timer? _timer;

  Duration get remaining => _countdown.remaining;
  double get fractionLeft => _countdown.fractionLeft;
  bool get isRunning => _countdown.isRunning;
  bool get isFinished => _countdown.isFinished;
  bool get isUntouched => _countdown.isUntouched;

  void start() {
    _countdown.start();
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

  void _refresh() {
    if (_countdown.isFinished) {
      _stopTimer();
      _signalEnd();
    }
    notifyListeners();
  }

  /// Dźwięk systemowy na komputerze, wibracja na telefonie.
  void _signalEnd() {
    unawaited(SystemSound.play(SystemSoundType.alert));
    unawaited(HapticFeedback.vibrate());
  }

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
