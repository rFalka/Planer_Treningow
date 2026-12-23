import 'exercise.dart';
import 'lighter_week.dart';
import 'strength_test.dart';
import 'workout.dart';
import 'workout_variant.dart';

/// Taper przed testem według przeglądu badań („Taper przed testem siły: co
/// mówią badania”).
///
/// W taperze serie spadają od razu mniej więcej o połowę (najmniej 2),
/// a powtórzenia i RIR zostają, bo intensywność ma się utrzymać; ćwiczenia
/// izolowane wypadają, a seria do upadku zmienia się w serię z RIR 1.
/// W ostatnich dniach przed testem najlepiej odpocząć; trening zaczęty wtedy
/// ma najwyżej 2 serie i RIR o 2 wyższy.
abstract final class Taper {
  /// RIR serii, która w planie była do upadku.
  static const amrapReserve = 1;

  /// Trening na fazę [phase]; w dniu testu bez zmian (test ma osobny
  /// trening).
  static Workout apply(Workout workout, TaperPhase phase) => switch (phase) {
    TaperPhase.taper => LighterWeek.reshape(
      workout,
      WorkoutVariant.taper,
      taper,
    ),
    TaperPhase.finalDays => LighterWeek.reshape(
      workout,
      WorkoutVariant.finalDays,
      light,
    ),
    TaperPhase.testDay => workout,
  };

  /// Odmiana treningu dla fazy [phase]; `null` w dniu testu.
  static WorkoutVariant? variantFor(TaperPhase phase) => switch (phase) {
    TaperPhase.taper => WorkoutVariant.taper,
    TaperPhase.finalDays => WorkoutVariant.finalDays,
    TaperPhase.testDay => null,
  };

  /// Mniej serii, te same powtórzenia i RIR. Trening wytrzymałościowy też
  /// traci około połowy pracy, a zachowuje intensywność.
  static Exercise taper(Exercise exercise) {
    if (exercise is EnduranceExercise) return exercise.halved;
    final sets = LighterWeek.setsFor(exercise.sets);
    return LighterWeek.halveSingleSet(exercise).copyWith(
      sets: sets,
      sideSets: exercise.sideSets?.map(LighterWeek.setsFor),
      reserveTargets: [
        for (final target in LighterWeek.pick(exercise, sets))
          target.amrap ? amrapReserve : target.reserve,
      ],
      amrapSets: const {},
    );
  }

  /// Najwyżej 2 serie z RIR o 2 wyższym, jak w lżejszym tygodniu.
  static Exercise light(Exercise exercise) {
    final lighter = LighterWeek.lighten(exercise);
    if (lighter.sets <= 2) return lighter;
    return lighter.copyWith(
      sets: 2,
      reserveTargets: lighter.reserveTargets.length <= 1
          ? lighter.reserveTargets
          : [lighter.reserveTargets.first, lighter.reserveTargets.last],
    );
  }
}
