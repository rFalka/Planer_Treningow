import 'language.dart';
import 'training_week.dart';

/// Powody opuszczenia treningu do wyboru w podsumowaniu tygodnia.
enum SkipCause {
  illness('Choroba', 'Illness'),
  noTime('Brak czasu', 'No time'),
  fatigue('Zmęczenie', 'Fatigue'),
  other('Inny', 'Other');

  const SkipCause(this._polish, this._english);

  final String _polish;
  final String _english;

  String get label => tr(_polish, _english);
}

/// Dlaczego podopieczny nie zrobił treningu.
class SkipReason {
  const SkipReason(this.cause, [this.note = '']);

  final SkipCause cause;

  /// Własny powód, gdy [cause] to [SkipCause.other].
  final String note;

  bool get _isOwn => cause == SkipCause.other && note.isNotEmpty;

  String get label => _isOwn ? note : cause.label;

  /// Powód w środku zdania; własny zostaje tak, jak go wpisano.
  String get inSentence => _isOwn ? note : cause.label.toLowerCase();

  @override
  bool operator ==(Object other) =>
      other is SkipReason && other.cause == cause && other.note == note;

  @override
  int get hashCode => Object.hash(cause, note);
}

/// Trening z planu trenera, którego w danym tygodniu nie było.
class SkippedWorkout {
  const SkippedWorkout({
    required this.week,
    required this.planId,
    required this.workoutName,
    this.reason,
  });

  final TrainingWeek week;

  /// Identyfikator planu u trenera.
  final String planId;
  final String workoutName;

  /// Powód; `null`, dopóki podopieczny go nie poda. Nie musi.
  final SkipReason? reason;

  /// Czy to ten sam opuszczony trening, nawet z innym powodem.
  bool isSameAs(SkippedWorkout other) =>
      week == other.week &&
      planId == other.planId &&
      workoutName == other.workoutName;

  SkippedWorkout withReason(SkipReason? reason) => SkippedWorkout(
    week: week,
    planId: planId,
    workoutName: workoutName,
    reason: reason,
  );

  @override
  bool operator ==(Object other) =>
      other is SkippedWorkout && isSameAs(other) && other.reason == reason;

  @override
  int get hashCode => Object.hash(week, planId, workoutName, reason);
}
