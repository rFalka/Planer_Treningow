/// Który trening z planu trenera to był.
///
/// Zapisuje się przy wynikach, żeby dało się je wysłać trenerowi także po
/// usunięciu planu. [workoutName] to nazwa z planu, bez dopisków, np.
/// „· taper”.
class AssignedWorkout {
  const AssignedWorkout({
    required this.planId,
    required this.planName,
    required this.workoutName,
    this.trainer = '',
  });

  /// Nazwa, pod którą w tygodniu planu jest dzień testu.
  static const testName = 'Test';

  /// Identyfikator planu u trenera.
  final String planId;
  final String planName;
  final String workoutName;

  /// Podpis trenera; pusty, gdy się nie podpisał.
  final String trainer;
}
