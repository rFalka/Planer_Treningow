import 'errors.dart';
import 'language.dart';

/// Odliczanie czasu ćwiczenia lub przerwy.
///
/// Pozostały czas wynika z zegara, a nie z liczby odświeżeń ekranu. Dzięki
/// temu odliczanie jest dokładne także wtedy, gdy system wstrzyma aplikację,
/// np. po zablokowaniu telefonu w trakcie przerwy.
///
/// Przed właściwym czasem może iść przygotowanie, np. 10 s na wejście
/// w pozycję przed front leverem. Oba odcinki liczy ten sam zegar, więc
/// ćwiczenie zaczyna się dokładnie na koniec przygotowania.
class Countdown {
  Countdown(
    this._total, {
    this._preparation = Duration.zero,
    this._now = DateTime.now,
  }) {
    if (_total <= Duration.zero) {
      throw ValidationException(
        tr(
          'Czas odliczania musi być dodatni.',
          'The countdown time must be positive.',
        ),
      );
    }
    _checkPreparation(_preparation);
  }

  Duration _total;
  Duration _preparation;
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

  /// Cały czas odliczania, razem z przedłużeniami, bez przygotowania.
  Duration get total => _total;

  /// Czas na przygotowanie przed właściwym odliczaniem.
  Duration get preparation => _preparation;

  /// Zmienia przygotowanie przed startem. W trakcie odliczania przesunęłoby
  /// ćwiczenie, więc wtedy nic nie robi.
  set preparation(Duration preparation) {
    _checkPreparation(preparation);
    if (isUntouched) _preparation = preparation;
  }

  static void _checkPreparation(Duration preparation) {
    if (preparation.isNegative) {
      throw ValidationException(
        tr(
          'Czas na przygotowanie nie może być ujemny.',
          'The preparation time cannot be negative.',
        ),
      );
    }
  }

  /// Ile zostało do startu ćwiczenia; zero, gdy już trwa.
  Duration get preparationLeft {
    final left = _preparation - _elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  /// Czy odliczanie ruszyło, ale trwa jeszcze przygotowanie.
  bool get isPreparing => !isUntouched && preparationLeft > Duration.zero;

  Duration get remaining {
    final elapsed = _elapsed - _preparation;
    if (elapsed.isNegative) return _total;
    final left = _total - elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  bool get isFinished => remaining == Duration.zero;

  bool get isRunning => _startedAt != null && !isFinished;

  bool get isUntouched => _startedAt == null && _elapsedBefore == Duration.zero;

  /// Ułamek pozostałego czasu, od 1 (początek) do 0 (koniec).
  double get fractionLeft => remaining.inMilliseconds / total.inMilliseconds;

  /// Ułamek pozostałego przygotowania, od 1 do 0.
  double get preparationFractionLeft => _preparation == Duration.zero
      ? 0
      : preparationLeft.inMilliseconds / _preparation.inMilliseconds;

  /// Uruchamia lub wznawia. Zakończone odliczanie rusza od początku.
  void start() {
    if (isRunning) return;
    if (isFinished) reset();
    _startedAt = _now();
  }

  /// Kończy przygotowanie i od razu zaczyna ćwiczenie.
  void skipPreparation() {
    if (!isPreparing) return;
    _elapsedBefore = _preparation;
    _startedAt = _now();
  }

  /// Wydłuża trwające odliczanie. Zakończonego nie wznawia.
  void extend(Duration by) {
    if (by <= Duration.zero) {
      throw ValidationException(
        tr(
          'Przedłużenie musi być dodatnie.',
          'The extension must be positive.',
        ),
      );
    }
    if (!isFinished) _total += by;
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
