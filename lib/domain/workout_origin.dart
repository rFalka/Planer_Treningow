/// Z którego treningu którego planu jest wynik.
///
/// Zapisuje się przy wynikach, żeby było wiadomo, co w tym tygodniu jest już
/// zrobione, a wyniki z planu trenera dało się wysłać także po usunięciu
/// planu. [workoutName] to nazwa z planu, bez dopisków, np. „· taper”.
class WorkoutOrigin {
  const WorkoutOrigin({
    required this.planId,
    required this.planName,
    required this.workoutName,
    this.trainer,
    this.week,
  });

  /// Nazwa, pod którą w tygodniu planu jest dzień testu.
  static const testName = 'Test';

  /// Identyfikator planu; dla planu od trenera ten, który plan ma u niego.
  final String planId;
  final String planName;
  final String workoutName;

  /// Podpis trenera, pusty, gdy się nie podpisał; `null` dla własnego planu.
  final String? trainer;

  /// Numer tygodnia planu, od 1; `null` w planie bez tygodni.
  final int? week;

  /// Czy to plan od trenera. Tylko takie wyniki można mu wysłać.
  bool get isFromTrainer => trainer != null;
}
