import '../../domain/exercise.dart';
import '../../domain/int_range.dart';
import '../../domain/set_pattern/set_pattern.dart';
import '../../domain/technique/technique.dart';
import '../../domain/week_change.dart';

/// To, co opisują pola pozycji menu „Specjalistyczne”: technika jednej serii,
/// układ ciężkich i lżejszych serii albo suma powtórzeń.
sealed class SpecialGoal {
  const SpecialGoal();

  /// Cel ćwiczenia; `null`, gdy to zwykłe ćwiczenie.
  static SpecialGoal? of(Exercise? exercise) => switch (exercise) {
    SpecialExercise(:final technique) => TechniqueGoal(technique),
    RepTotalExercise(:final total, :final sets) => RepTotalGoal(
      total: total,
      sets: sets,
    ),
    StrengthExercise(:final sets, :final reps, :final BackOff pattern) =>
      TopSetGoal(sets: sets, reps: reps, backOff: pattern),
    StrengthExercise(:final reps, :final Pyramid pattern) => PyramidGoal(
      reps: reps,
      pyramid: pattern,
    ),
    _ => null,
  };

  /// Cel od wybranego tygodnia; `null`, gdy zmiana go nie dotyczy.
  static SpecialGoal? ofChange(WeekChange change) => switch (change) {
    WeekChange(:final technique?) => TechniqueGoal(technique),
    WeekChange(:final total?, :final sets?) => RepTotalGoal(
      total: total,
      sets: sets,
    ),
    WeekChange(:final sets?, :final range?, :final BackOff pattern) =>
      TopSetGoal(sets: sets, reps: range, backOff: pattern),
    WeekChange(:final range?, :final Pyramid pattern) => PyramidGoal(
      reps: range,
      pyramid: pattern,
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

final class PyramidGoal extends SpecialGoal {
  const PyramidGoal({required this.reps, required this.pyramid});

  /// Powtórzenia top setu.
  final IntRange reps;
  final Pyramid pyramid;
}

final class RepTotalGoal extends SpecialGoal {
  const RepTotalGoal({required this.total, required this.sets});

  final int total;

  /// Limit serii, w którym trzeba się zmieścić.
  final int sets;
}
