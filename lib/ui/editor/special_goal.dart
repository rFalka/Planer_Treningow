import '../../domain/back_off.dart';
import '../../domain/exercise.dart';
import '../../domain/int_range.dart';
import '../../domain/technique/technique.dart';
import '../../domain/week_change.dart';

/// To, co opisują pola pozycji menu „Specjalistyczne”: technika jednej serii
/// albo podział serii na ciężkie i lżejsze.
sealed class SpecialGoal {
  const SpecialGoal();

  /// Cel ćwiczenia; `null`, gdy to zwykłe ćwiczenie.
  static SpecialGoal? of(Exercise? exercise) => switch (exercise) {
    SpecialExercise(:final technique) => TechniqueGoal(technique),
    StrengthExercise(:final sets, :final reps, :final backOff?) => TopSetGoal(
      sets: sets,
      reps: reps,
      backOff: backOff,
    ),
    _ => null,
  };

  /// Cel od wybranego tygodnia; `null`, gdy zmiana go nie dotyczy.
  static SpecialGoal? ofChange(WeekChange change) => switch (change) {
    WeekChange(:final technique?) => TechniqueGoal(technique),
    WeekChange(:final sets?, :final range?, :final backOff?) => TopSetGoal(
      sets: sets,
      reps: range,
      backOff: backOff,
    ),
    _ => null,
  };
}

final class TechniqueGoal extends SpecialGoal {
  const TechniqueGoal(this.technique);

  final Technique technique;
}

final class TopSetGoal extends SpecialGoal {
  const TopSetGoal({
    required this.sets,
    required this.reps,
    required this.backOff,
  });

  /// Wszystkie serie, ciężkie i lżejsze.
  final int sets;

  /// Powtórzenia w ciężkich seriach.
  final IntRange reps;
  final BackOff backOff;
}
