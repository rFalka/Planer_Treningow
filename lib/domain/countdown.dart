import 'errors.dart';

/// Odliczanie czasu ćwiczenia lub przerwy.
///
/// Pozostały czas wynika z zegara, a nie z liczby odświeżeń ekranu. Dzięki
/// temu odliczanie jest dokładne także wtedy, gdy system wstrzyma aplikację,
/// np. po zablokowaniu telefonu w trakcie przerwy.
class Countdown {
  Countdown(this.total, {this._now = DateTime.now}) {
    if (total <= Duration.zero) {
      throw const ValidationException('Czas odliczania musi być dodatni.');
    }
  }

  final Duration total;
  final DateTime Function() _now;

  /// Czas odliczony przed ostatnią pauzą.
  Duration _elapsedBefore = Duration.zero;

  /// Moment ostatniego uruchomienia; `null`, gdy odliczanie stoi.
  DateTime? _startedAt;

  Duration get _elapsed {
    final startedAt = _startedAt;
    if (startedAt == null) return _elapsedBefore;
    final sinceStart = _now().difference(startedAt);
    // Cofnięcie zegara systemowego nie może wydłużyć odliczania.
    return _elapsedBefore +
        (sinceStart.isNegative ? Duration.zero : sinceStart);
  }

  Duration get remaining {
    final left = total - _elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  bool get isFinished => remaining == Duration.zero;

  bool get isRunning => _startedAt != null && !isFinished;

  bool get isUntouched => _startedAt == null && _elapsedBefore == Duration.zero;

  /// Ułamek pozostałego czasu, od 1 (początek) do 0 (koniec).
  double get fractionLeft => remaining.inMilliseconds / total.inMilliseconds;

  /// Uruchamia lub wznawia. Zakończone odliczanie rusza od początku.
  void start() {
    if (isRunning) return;
    if (isFinished) reset();
    _startedAt = _now();
  }

  void pause() {
    _elapsedBefore = _elapsed;
    _startedAt = null;
  }

  void reset() {
    _elapsedBefore = Duration.zero;
    _startedAt = null;
  }
}
