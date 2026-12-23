import 'app_settings.dart';
import 'comeback.dart';
import 'completed_workout.dart';
import 'endurance_protocol.dart';
import 'endurance_result.dart';
import 'errors.dart';
import 'exercise.dart';
import 'language.dart';
import 'protocol_run.dart';
import 'recording/protocol_fitting.dart';
import 'recording/recording.dart';
import 'todays_workout.dart';
import 'training_plan.dart';
import 'workout.dart';
import 'workout_origin.dart';

/// Trening z planu zrobiony samym zegarkiem, bez aplikacji.
///
/// Protokół z planu kładzie się na zapisie z pliku, a wynik ma taką samą
/// postać, jak gdyby odcinki odliczała aplikacja. Historia, Postępy i kod dla
/// trenera nie widzą więc różnicy.
class WatchWorkout {
  WatchWorkout._(this.recording, this._start, this._origin, this._today);

  /// Trening [workout] w postaci z dnia, w którym zrobiono [recording], np.
  /// z protokołem z tamtego tygodnia planu.
  factory WatchWorkout.of(
    Recording recording, {
    required TrainingPlan plan,
    required Workout workout,
    AppSettings settings = const AppSettings(),
    Comeback? comeback,
  }) {
    if (!recording.hasDate) {
      throw ValidationException(
        tr(
          'Zegarek nie zapisał w tym pliku daty, więc nie wiadomo, kiedy był '
              'ten trening.',
          'The watch did not save the date in this file, so there is no '
              'telling when this workout was.',
        ),
      );
    }
    final start = recording.start.toLocal();
    final planned = plan
        .workoutsAt(start)
        .where((other) => other.name == workout.name)
        .firstOrNull;
    return WatchWorkout._(
      recording,
      start,
      plan.originOf(workout.name, now: start),
      TodaysWorkout.of(
        plan,
        planned ?? workout,
        now: start,
        settings: settings,
        comeback: comeback,
      ),
    );
  }

  /// Czy w [workout] jest co wziąć z zegarka.
  static bool isPossibleFor(Workout workout) =>
      _protocolsOf(workout).isNotEmpty;

  final Recording recording;
  final DateTime _start;
  final WorkoutOrigin _origin;
  final TodaysWorkout _today;

  String get name => _today.workout.name;

  /// Protokoły tego treningu, zwykle jeden.
  List<EnduranceExercise> get protocols => _protocolsOf(_today.workout);

  static List<EnduranceExercise> _protocolsOf(Workout workout) => workout
      .exercisesIn(WorkoutPhase.main)
      .whereType<EnduranceExercise>()
      .toList();

  /// Protokół [exercise] znaleziony w zapisie.
  WatchRun find(EnduranceExercise exercise) {
    final (:steps, :clarity) = placeProtocol(recording, exercise.protocol);
    return WatchRun._(recording, _start, exercise, steps, clarity);
  }

  /// Trening do historii z wynikiem [result] protokołu [exercise].
  ///
  /// Gdy resztę tego treningu zrobiono tego samego dnia z aplikacją, wynik
  /// trafia do tamtego wpisu z [history], bo w planie to jeden trening.
  CompletedWorkout completed(
    EnduranceExercise exercise,
    EnduranceResult result, {
    required DateTime addedAt,
    Iterable<CompletedWorkout> history = const [],
  }) {
    final log = ExerciseLog(
      exerciseName: exercise.name,
      exercise: exercise,
      results: [result],
    );
    final sameDay = history.where(_isSameTraining).firstOrNull;
    if (sameDay != null &&
        sameDay.logs.any(
          (other) =>
              exerciseKey(other.exerciseName) == exerciseKey(log.exerciseName),
        )) {
      throw ValidationException(
        tr(
          'Ten trening ma już wynik „${exercise.name}” z tego dnia. Samo '
              'tętno dołączysz do niego w Postępach.',
          'This workout already has a “${exercise.name}” result from that '
              'day. You can attach the heart rate to it in Progress.',
        ),
      );
    }
    final workout =
        sameDay?.withLog(log, finishedAt: result.endedAt) ??
        CompletedWorkout(
          workoutName: name,
          startedAt: _start,
          finishedAt: _start.add(recording.length),
          variant: _today.variant,
          origin: _origin,
          logs: [log],
        );
    final measured = recording.heartRate?.addedOn(addedAt);
    if (measured == null) return workout;
    final track = measured.cutAround(result.startedAt, result.endedAt);
    if (track == null) return workout;
    return workout.withHeartRate(workout.heartRate?.joined(track) ?? track);
  }

  bool _isSameTraining(CompletedWorkout other) {
    final origin = other.origin;
    final day = other.startedAt.toLocal();
    return origin != null &&
        origin.planId == _origin.planId &&
        origin.workoutName == _origin.workoutName &&
        day.year == _start.year &&
        day.month == _start.month &&
        day.day == _start.day;
  }
}

/// Protokół z planu położony na zapisie z zegarka. Miejsce wybiera program,
/// a ćwiczący może je przesunąć.
class WatchRun {
  WatchRun._(
    this._recording,
    this._start,
    this.exercise,
    this._steps,
    this._clarity, {
    this._shift = Duration.zero,
  });

  final Recording _recording;
  final DateTime _start;
  final EnduranceExercise exercise;
  final List<PlacedStep> _steps;
  final double _clarity;
  final Duration _shift;

  /// Poniżej tej różnicy między wysiłkiem i przerwami protokół pewnie nie jest
  /// z tego treningu.
  static const _clear = 0.4;

  /// Czy wysiłek i przerwy z planu widać w zapisie. Ciągły wysiłek nie ma
  /// przerw, więc nie ma też czego sprawdzić.
  bool get isClear =>
      _clarity >= _clear ||
      exercise.protocol.steps
              .where((step) => step.role == StepRole.work)
              .length ==
          1;

  /// Ile odcinków planu objął zapis i ile ich było.
  ({int done, int planned}) get coverage =>
      (done: _steps.length, planned: exercise.protocol.steps.length);

  /// Początek pierwszego wysiłku, licząc od początku zapisu.
  Duration get firstWorkAt {
    final steps = exercise.protocol.steps;
    final first = _steps.firstWhere(
      (placed) => steps[placed.step].role == StepRole.work,
      orElse: () => _steps.first,
    );
    return first.range.from + _shift;
  }

  /// Przesunięte o [change], o ile nic nie wyjdzie poza zapis.
  WatchRun shiftedBy(Duration change) {
    final shift = _shift + change;
    final fits =
        !(_steps.first.range.from + shift).isNegative &&
        _steps.last.range.to + shift <= _recording.length;
    return fits
        ? WatchRun._(
            _recording,
            _start,
            exercise,
            _steps,
            _clarity,
            shift: shift,
          )
        : this;
  }

  /// Zakończony przebieg, taki jak po protokole zrobionym z aplikacją.
  ProtocolRun get run {
    final first = _steps.first.range.from;
    return ProtocolRun.restored(
      exercise.protocol.steps,
      startedAt: _start.add(first + _shift),
      laps: [
        for (final (:step, :range) in _steps)
          if (range.to - range.from >= const Duration(seconds: 1))
            (
              step: step,
              start: range.from - first,
              duration: range.to - range.from,
            ),
      ],
    );
  }
}
