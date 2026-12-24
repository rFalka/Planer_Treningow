import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import '../domain/endurance_protocol.dart';
import '../domain/protocol_run.dart';
import 'signal.dart';
import 'signal_player.dart';

/// Łączy [ProtocolRun] z ekranem: odświeża go, przełącza odcinki i daje
/// sygnały.
///
/// Trzy ostatnie sekundy odcinka i jego zmiana mają dźwięk, bo na bieżni
/// trudno patrzeć na telefon. Początek wysiłku brzmi inaczej niż początek
/// przerwy, a przy zmiennym tempie mocniejszy odcinek inaczej niż lżejszy.
class ProtocolController extends ChangeNotifier {
  ProtocolController(this.run, {this.onProgress}) {
    if (!run.isFinished) {
      _timer = Timer.periodic(_refreshInterval, (_) => _refresh());
    }
  }

  static const _refreshInterval = Duration(milliseconds: 100);

  /// Długi odcinek zapisuje się też w trakcie. Gdy system zamknie aplikację,
  /// „Zakończ i zapisz” zachowa wtedy to, co już zrobione.
  static const _reportInterval = Duration(seconds: 30);

  final ProtocolRun run;

  /// Wywoływane po każdej zmianie odcinka i pauzie, a w długim odcinku co pół
  /// minuty, żeby zapisać postęp.
  final VoidCallback? onProgress;
  Timer? _timer;
  late DateTime _reportedAt = now;

  /// Pełne sekundy do końca odcinka przy ostatnim odświeżeniu.
  int? _secondsLeft;

  DateTime get now => clock.now();
  Duration get elapsed => run.elapsedAt(now);
  Duration? get remaining => run.remainingAt(now);

  /// Ułamek pozostałego odcinka, od 1 do 0. Dystansu aplikacja nie mierzy,
  /// więc krąg jest wtedy pełny.
  double get fractionLeft {
    final total = run.current?.length.duration;
    final left = remaining;
    return total == null || left == null
        ? 1
        : left.inMilliseconds / total.inMilliseconds;
  }

  void _refresh() {
    if (run.advance(now)) return _stepChanged();
    // Przebieg może się też skończyć poza tą klasą, razem z treningiem.
    if (run.isFinished) return _stop();
    _signalLastSeconds();
    if (!run.isPaused && now.difference(_reportedAt) >= _reportInterval) {
      _report();
    }
    notifyListeners();
  }

  void _report() {
    _reportedAt = now;
    onProgress?.call();
  }

  void _signalLastSeconds() {
    final left = run.isPaused ? null : remaining;
    if (left == null) return;
    final seconds = (left.inMilliseconds / 1000).ceil();
    if (seconds == _secondsLeft) return;
    _secondsLeft = seconds;
    if (seconds >= 1 && seconds <= 3) unawaited(playSignal(Signal.tick));
  }

  /// Po powrocie do aplikacji mogło minąć kilka odcinków, ale sygnał jest
  /// jeden, dla bieżącego.
  void _stepChanged() {
    _secondsLeft = null;
    if (run.isFinished) _stop();
    unawaited(playSignal(_startsEffort ? Signal.start : Signal.end));
    _report();
    notifyListeners();
  }

  /// Czy bieżący odcinek jest wysiłkiem, i to nie lżejszym niż ten tuż przed
  /// nim.
  bool get _startsEffort {
    final current = run.current;
    if (current == null || current.role != StepRole.work) return false;
    final previous = run.index == 0 ? null : run.steps[run.index - 1];
    return previous == null ||
        !current.continues(previous) ||
        current.level >= previous.level;
  }

  void togglePause() {
    run.isPaused ? run.resume(now) : run.pause(now);
    _report();
    notifyListeners();
  }

  void skip() {
    run.skip(now);
    _stepChanged();
  }

  void back() {
    run.back(now);
    _secondsLeft = null;
    _report();
    notifyListeners();
  }

  void finish() {
    run.finish(now);
    _stop();
    _report();
    notifyListeners();
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }
}
