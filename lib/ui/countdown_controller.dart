import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import '../domain/countdown.dart';
import 'end_signal.dart';

/// Łączy [Countdown] z ekranem: odświeża go w trakcie odliczania i daje sygnał
/// na koniec.
class CountdownController extends ChangeNotifier {
  CountdownController(Duration total)
    : _countdown = Countdown(total, now: clock.now);

  static const _refreshInterval = Duration(milliseconds: 100);

  final Countdown _countdown;
  Timer? _timer;

  Duration get total => _countdown.total;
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

  void extend(Duration by) {
    _countdown.extend(by);
    notifyListeners();
  }

  void _refresh() {
    if (_countdown.isFinished) {
      _stopTimer();
      unawaited(playEndSignal());
    }
    notifyListeners();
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
