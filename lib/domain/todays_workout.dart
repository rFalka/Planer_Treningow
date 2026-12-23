import 'app_settings.dart';
import 'comeback.dart';
import 'lighter_week.dart';
import 'strength_test.dart';
import 'taper.dart';
import 'workout.dart';
import 'training_plan.dart';
import 'workout_variant.dart';

/// Trening z planu w postaci na dziś: zwykły, w deloadzie, w taperze,
/// w lżejszym tygodniu albo po przerwie. Podgląd i sam trening pytają o to
/// samo, więc zawsze pokazują to samo.
///
/// W bloku deloadu trening zostaje dokładnie taki, jak go rozpisano: jest już
/// lżejszy, więc nic więcej z niego nie ubywa. Taper przed testem nie zależy od asystenta i ma pierwszeństwo przed
/// lżejszym tygodniem. W lżejszym tygodniu trening z własnego planu
/// z włączonym asystentem ma mniej serii i wyższy RIR; plan od trenera
/// zostaje taki, jak go napisał. Tak samo w pierwszym tygodniu po dłuższej
/// przerwie: mniej serii ma tylko własny plan.
class TodaysWorkout {
  const TodaysWorkout._(
    this.workout, {
    this.variant,
    this.taperPhase,
    this.comeback,
    this.hasFewerSets = false,
  });

  factory TodaysWorkout.of(
    TrainingPlan plan,
    Workout workout, {
    required DateTime now,
    AppSettings settings = const AppSettings(),
    Comeback? comeback,
  }) {
    if (plan.weekAt(now)?.isDeload ?? false) {
      const variant = WorkoutVariant.deload;
      return TodaysWorkout._(
        workout.copyWith(name: '${workout.name} · ${variant.label}'),
        variant: variant,
      );
    }
    final phase = plan.taperPhaseAt(now);
    if (phase != null) {
      if (Taper.variantFor(phase) case final variant?) {
        return TodaysWorkout._(
          Taper.apply(workout, phase),
          variant: variant,
          taperPhase: phase,
        );
      }
    }
    if (plan.assistantEnabled &&
        !plan.isFromTrainer &&
        settings.isLighterWeek(now)) {
      return TodaysWorkout._(
        LighterWeek.apply(workout),
        variant: WorkoutVariant.lighter,
      );
    }
    final isRelieved =
        plan.assistantEnabled &&
        settings.suggestsWeights &&
        (comeback?.reductionAt(now) ?? 0) > 0;
    if (!isRelieved) return TodaysWorkout._(workout);
    final hasFewerSets = !plan.isFromTrainer && comeback!.hasFewerSetsAt(now);
    return TodaysWorkout._(
      hasFewerSets ? Comeback.trim(workout) : workout,
      comeback: comeback,
      hasFewerSets: hasFewerSets,
    );
  }

  final Workout workout;
  final WorkoutVariant? variant;

  /// Faza taperu, gdy to ona zmienia trening.
  final TaperPhase? taperPhase;

  /// Powrót po przerwie, gdy trwa ulga i nie ma ważniejszej zmiany.
  final Comeback? comeback;

  /// Czy po przerwie jest też mniej serii; w planie od trenera nigdy.
  final bool hasFewerSets;
}
