import 'endurance_protocol.dart';
import 'endurance_result.dart';
import 'errors.dart';
import 'language.dart';

/// Przebieg protokołu w trakcie treningu: który odcinek trwa, ile z niego
/// zostało i co już zrobiono.
///
/// Jak w [Countdown] czas wynika z zegara, a nie z liczby odświeżeń ekranu.
/// Gdy telefon wstrzyma aplikację, [advance] dogania odcinki, które w tym
/// czasie minęły. Odcinek na dystans kończy dopiero [skip], bo aplikacja nie
/// mierzy drogi.
class ProtocolRun {
  ProtocolRun(this.steps, {required this.startedAt})
    : _laps = [],
      _stepStartedAt = startedAt {
    if (steps.isEmpty) {
      throw SessionStateException(
        tr('Protokół nie ma odcinków.', 'The protocol has no intervals.'),
      );
    }
  }

  /// Przebieg odtworzony z zapisu. Bez [stepStartedAt] jest zakończony.
  ProtocolRun.restored(
    this.steps, {
    required this.startedAt,
    required List<Lap> laps,
    int? index,
    DateTime? stepStartedAt,
    this._paused = Duration.zero,
    this._pausedAt,
  }) : _laps = [...laps],
       _stepStartedAt = stepStartedAt ?? startedAt,
       _index = stepStartedAt == null
           ? steps.length
           : (index ?? 0).clamp(0, steps.length);

  /// Krótsze zatrzymanie na odcinku to pomyłka, więc „wstecz” wraca wtedy do
  /// poprzedniego, jak w odtwarzaczu muzyki.
  static const backTolerance = Duration(seconds: 3);

  final List<ProtocolStep> steps;
  final DateTime startedAt;
  final List<Lap> _laps;
  int _index = 0;

  /// Początek bieżącego odcinka i czas jego pauz.
  DateTime _stepStartedAt;
  Duration _paused = Duration.zero;
  DateTime? _pausedAt;

  /// Wykonane odcinki po kolei.
  List<Lap> get laps => List.unmodifiable(_laps);

  /// Numer bieżącego odcinka, od zera; po zakończeniu liczba odcinków.
  int get index => _index;

  bool get isFinished => _index >= steps.length;
  bool get isPaused => _pausedAt != null && !isFinished;

  ProtocolStep? get current => steps.elementAtOrNull(_index);
  ProtocolStep? get next => steps.elementAtOrNull(_index + 1);

  DateTime get stepStartedAt => _stepStartedAt;
  Duration get paused => _paused;
  DateTime? get pausedAt => _pausedAt;

  /// Czas bieżącego odcinka bez pauz.
  Duration elapsedAt(DateTime now) {
    final elapsed = (_pausedAt ?? now).difference(_stepStartedAt) - _paused;
    // Cofnięcie zegara telefonu nie może dać czasu ujemnego.
    return elapsed.isNegative ? Duration.zero : elapsed;
  }

  /// Ile zostało do końca odcinka; `null` w odcinku na dystans i po
  /// zakończeniu.
  Duration? remainingAt(DateTime now) {
    final duration = current?.length.duration;
    if (duration == null) return null;
    final left = duration - elapsedAt(now);
    return left.isNegative ? Duration.zero : left;
  }

  /// Ile zostało do końca protokołu: czas odcinków na czas i metry tych na
  /// dystans.
  ({Duration time, int meters}) leftAt(DateTime now) {
    var time = remainingAt(now) ?? Duration.zero;
    var meters = current?.length.meters ?? 0;
    for (final step in steps.skip(_index + 1)) {
      time += step.length.duration ?? Duration.zero;
      meters += step.length.meters ?? 0;
    }
    return (time: time, meters: meters);
  }

  /// Kończy odcinki na czas, które do chwili [now] minęły, i zwraca, czy
  /// jakiś się skończył.
  bool advance(DateTime now) {
    var changed = false;
    while (!isPaused) {
      final duration = current?.length.duration;
      if (duration == null || elapsedAt(now) < duration) break;
      _close(duration, at: _stepStartedAt.add(_paused + duration));
      changed = true;
    }
    return changed;
  }

  void pause(DateTime now) {
    advance(now);
    if (!isFinished) _pausedAt ??= now;
  }

  void resume(DateTime now) {
    final pausedAt = _pausedAt;
    if (pausedAt == null) return;
    final pause = now.difference(pausedAt);
    if (!pause.isNegative) _paused += pause;
    _pausedAt = null;
  }

  /// Kończy bieżący odcinek przed czasem albo odcinek na dystans. Następny
  /// rusza od razu, także po pauzie. Odcinek, który w tej chwili skończył się
  /// sam, nie zabiera ze sobą następnego.
  void skip(DateTime now) {
    if (advance(now) || isFinished) return;
    _close(elapsedAt(now), at: now);
  }

  /// Zaczyna bieżący odcinek od nowa, a tuż po jego początku wraca do
  /// poprzedniego.
  void back(DateTime now) {
    if (isFinished) return;
    if (elapsedAt(now) <= backTolerance && _index > 0) {
      _index--;
      if (_laps.isNotEmpty && _laps.last.step == _index) _laps.removeLast();
    }
    _open(now);
    if (_pausedAt != null) _pausedAt = now;
  }

  /// Kończy protokół wcześniej. Przerwany odcinek liczy się tyle, ile trwał.
  void finish(DateTime now) {
    advance(now);
    if (isFinished) return;
    _close(elapsedAt(now), at: now);
    _index = steps.length;
  }

  void _close(Duration duration, {required DateTime at}) {
    final seconds = Duration(seconds: (duration.inMilliseconds / 1000).round());
    if (seconds > Duration.zero) {
      _laps.add((
        step: _index,
        start: Duration(
          seconds: (_stepStartedAt.difference(startedAt).inMilliseconds / 1000)
              .round(),
        ),
        duration: seconds,
      ));
    }
    _index++;
    _open(at);
    _pausedAt = null;
  }

  void _open(DateTime at) {
    _stepStartedAt = at;
    _paused = Duration.zero;
  }
}
