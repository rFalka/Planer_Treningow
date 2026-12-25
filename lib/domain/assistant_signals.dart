import 'dart:math' as math;

import 'app_settings.dart';
import 'completed_workout.dart';
import 'exercise.dart';
import 'formatting.dart';
import 'language.dart';
import 'progress.dart';
import 'strength_model.dart';

enum SignalKind {
  plateau('Zastój', 'Plateau'),
  decline('Spadek', 'Decline'),
  calibration('Kalibracja RIR', 'RIR calibration'),
  comeback('Powrót po przerwie', 'Back after a break');

  const SignalKind(this._polish, this._english);

  final String _polish;
  final String _english;

  String get label => tr(_polish, _english);
}

/// Kto czyta sygnały. Od tego zależy, co może z nimi zrobić.
enum SignalReader {
  /// Ćwiczący według własnego planu: może sam zacząć lżejszy tydzień.
  athlete,

  /// Podopieczny: zmiany w planie omawia z trenerem.
  client,

  /// Trener, który ogląda wyniki podopiecznego.
  trainer,
}

/// Sygnał asystenta na podsumowaniu po treningu.
class AssistantSignal {
  const AssistantSignal({
    required this.kind,
    required this.message,
    this.exerciseName,
    this.suggestsLighterWeek = false,
    this.suggestedCorrection,
  });

  final SignalKind kind;
  final String message;

  /// Ćwiczenie, którego dotyczy; `null`, gdy całego treningu.
  final String? exerciseName;

  /// Czy pod sygnałem pokazać przycisk „Lżejszy tydzień”.
  final bool suggestsLighterWeek;

  /// Poprawka RIR do ustawienia jednym przyciskiem; `null` poza kalibracją.
  final double? suggestedCorrection;
}

/// Szuka sygnałów po zapisanym treningu: zastoju, spadku, kalibracji RIR
/// i powrotu po przerwie.
///
/// Zastój i spadek liczy z filtra modelu eksperymentalnego, bez treningów
/// z lżejszego tygodnia i z ulgą po przerwie oraz bez ćwiczeń izolowanych.
/// Zastój liczy się od nowa od powrotu po przerwie. Lżejszy tydzień
/// proponuje tylko temu, kto ćwiczy według własnego planu.
class SignalFinder {
  const SignalFinder({
    this.reserveCorrection = AppSettings.defaultReserveCorrection,
    this.reader = SignalReader.athlete,
  });

  final double reserveCorrection;
  final SignalReader reader;

  static const plateauDays = 28;
  static const plateauMinSessions = 4;
  static const plateauGrowth = 0.01;
  static const declineDrop = 0.05;
  static const declineReserve = -1.0;
  static const calibrationMinSets = 3;
  static const calibrationMinShift = 1.0;

  static String get _trainerNote =>
      tr(' Do omówienia z trenerem.', ' Discuss it with your coach.');

  ExperimentalModel get _model =>
      ExperimentalModel(reserveCorrection: reserveCorrection);

  /// Sygnały po [workout]; [history] zawiera już ten trening.
  List<AssistantSignal> after(
    CompletedWorkout workout,
    TrainingHistory history,
  ) {
    final calibration = _calibration(workout, history);
    if (workout.variant != null) return [?calibration];
    final comeback = history.comebackAt(workout.startedAt);
    // Bez ulgi w żadnym ćwiczeniu, np. z wyłączoną podpowiedzią ciężaru, nie
    // ma o czym mówić.
    if (comeback != null &&
        comeback.since == workout.startedAt &&
        workout.logs.any((log) => log.isRelieved)) {
      final hasFewerSets =
          reader == SignalReader.athlete &&
          comeback.hasFewerSetsAt(workout.startedAt);
      return [
        AssistantSignal(
          kind: SignalKind.comeback,
          message: tr(
            'Pierwszy trening po ${comeback.pause.days} dniach przerwy: '
                'ciężary o ${formatPercent(comeback.startReduction)}% niższe '
                'niż przed przerwą'
                '${hasFewerSets ? ', w tym tygodniu także mniej serii' : ''}. '
                '${comeback.plan} Do tego czasu progresja czeka.',
            'First workout after a ${comeback.pause.days}-day break: '
                'weights ${formatPercent(comeback.startReduction)}% lower '
                'than before '
                'it${hasFewerSets ? ', and fewer sets this week' : ''}. '
                '${comeback.plan} Until then, progression waits.',
          ),
        ),
        ?calibration,
      ];
    }
    final signals = <AssistantSignal>[];
    for (final log in workout.logs) {
      final exercise = log.exercise;
      if (exercise == null ||
          !exercise.countsForOneRepMax ||
          !exercise.tracksWeight ||
          exercise.isIsolation ||
          log.isRelieved) {
        continue;
      }
      final summary = history.exerciseNamed(log.exerciseName);
      if (summary == null) continue;
      final entries = summary.entries.reversed
          .where((entry) => !entry.isReduced && entry.countsForOneRepMax)
          .toList();
      final signal =
          _decline(log.exerciseName, entries) ??
          _plateau(log.exerciseName, entries, comeback?.since);
      if (signal != null) signals.add(signal);
    }
    return [...signals, ?calibration];
  }

  /// Sygnały z kilku treningów, np. z ostatniego tygodnia podopiecznego.
  /// O ćwiczeniu mówi ostatni trening, w którym było, bo wcześniejszy sygnał
  /// mógł się już wyjaśnić.
  List<AssistantSignal> afterAll(
    Iterable<CompletedWorkout> workouts,
    TrainingHistory history,
  ) {
    final newestFirst = workouts.toList()
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    final examined = <String>{};
    final kinds = <SignalKind>{};
    final signals = <AssistantSignal>[];
    for (final workout in newestFirst) {
      final then = history.before(
        workout.startedAt.add(const Duration(milliseconds: 1)),
      );
      for (final signal in after(workout, then)) {
        final isNew = switch (signal.exerciseName) {
          final name? => !examined.contains(exerciseKey(name)),
          null => kinds.add(signal.kind),
        };
        if (isNew) signals.add(signal);
      }
      examined.addAll([
        for (final log in workout.logs) exerciseKey(log.exerciseName),
      ]);
    }
    return signals;
  }

  AssistantSignal _forPlan(
    SignalKind kind,
    String exerciseName,
    String message,
  ) => AssistantSignal(
    kind: kind,
    exerciseName: exerciseName,
    message: reader == SignalReader.client ? '$message$_trainerNote' : message,
    suggestsLighterWeek: reader == SignalReader.athlete,
  );

  /// Spadek: dwa ostatnie treningi ponad 5% poniżej szacunku sprzed nich
  /// albo w obu RIR średnio co najmniej o 1 niżej niż w planie.
  AssistantSignal? _decline(String name, List<ExerciseEntry> entries) {
    if (entries.length < 2) return null;
    final lastTwo = entries.sublist(entries.length - 2);
    final shortfalls = [for (final entry in lastTwo) _reserveShortfall(entry)];
    if (shortfalls.every((value) => value != null && value <= declineReserve)) {
      final mean = (shortfalls[0]! + shortfalls[1]!) / 2;
      return _forPlan(
        SignalKind.decline,
        name,
        tr(
          '$name: w dwóch ostatnich treningach RIR średnio o '
              '${_oneDecimal(-mean)} niższy niż w planie.',
          '$name: in the last two workouts the RIR was on average '
              '${_oneDecimal(-mean)} lower than planned.',
        ),
      );
    }

    final samples = [for (final entry in entries) ?StrengthSample.of(entry)];
    if (samples.length < 3) return null;
    final before = samples.sublist(0, samples.length - 2);
    final reference = _model.stateAt(before, samples[samples.length - 2].date);
    if (reference == null) return null;
    final drops = [
      for (final sample in samples.sublist(samples.length - 2))
        _singleEstimate(sample, reference) / reference.oneRepMaxKg - 1,
    ];
    if (drops.every((drop) => drop < -declineDrop)) {
      final worst = drops.reduce(math.min);
      return _forPlan(
        SignalKind.decline,
        name,
        tr(
          '$name: dwa ostatnie treningi poniżej szacunku 1RM '
              '(do ${_percent(-worst)}% mniej).',
          '$name: the last two workouts were below the estimated '
              '1RM (up to ${_percent(-worst)}% less).',
        ),
      );
    }
    return null;
  }

  /// Zastój: co najmniej 4 treningi w ostatnich 4 tygodniach, a szacunek
  /// z filtra wzrósł o mniej niż 1%. Liczą się treningi od [since], czyli od
  /// powrotu po przerwie: przerwa i tygodnie z ulgą to nie zastój.
  AssistantSignal? _plateau(
    String name,
    List<ExerciseEntry> entries,
    DateTime? since,
  ) {
    final samples = [
      for (final entry in entries)
        if (since == null || !entry.date.isBefore(since))
          ?StrengthSample.of(entry),
    ];
    if (samples.length < plateauMinSessions + 1) return null;
    final estimates = _model.estimates(samples);
    final latest = estimates.last;
    final cutoff = latest.date.subtract(const Duration(days: plateauDays));
    final referenceIndex = estimates.lastIndexWhere(
      (estimate) => !estimate.date.isAfter(cutoff),
    );
    if (referenceIndex < 0) return null;
    if (estimates.length - 1 - referenceIndex < plateauMinSessions) {
      return null;
    }
    final reference = estimates[referenceIndex];
    final growth = latest.kilograms / reference.kilograms - 1;
    if (growth >= plateauGrowth) return null;
    final weeks = latest.date.difference(reference.date).inDays ~/ 7;
    return _forPlan(
      SignalKind.plateau,
      name,
      tr(
        '$name: szacunek 1RM bez wyraźnego wzrostu od $weeks tygodni '
            '(${growth >= 0 ? '+' : '−'}${_percent(growth.abs())}%).',
        '$name: no clear growth in estimated 1RM for $weeks weeks '
            '(${growth >= 0 ? '+' : '−'}${_percent(growth.abs())}%).',
      ),
    );
  }

  /// Kalibracja RIR po treningu z serią do upadku: o ile serie do upadku
  /// różnią się od przewidywań z wpisywanych RIR, we wszystkich ćwiczeniach.
  AssistantSignal? _calibration(
    CompletedWorkout workout,
    TrainingHistory history,
  ) {
    final hadToFailure = workout.logs.any(
      (log) => log.results.any((result) => result.toFailure),
    );
    if (!hadToFailure) return null;
    final residuals = <double>[];
    for (final summary in history.exercises) {
      final samples = StrengthSample.fromSummary(summary);
      for (final (index, sample) in samples.indexed) {
        if (!sample.toFailure) continue;
        final reported = [
          for (final earlier in samples.take(index))
            if (earlier.source == ReserveSource.reported) earlier,
        ];
        if (reported.length < 2) continue;
        final state = _model.stateAt(reported, sample.date);
        if (state == null) continue;
        residuals.add(sample.reps - state.repsToFailureAt(sample.loadKg));
      }
    }
    if (residuals.length < calibrationMinSets) return null;
    final mean = residuals.reduce((a, b) => a + b) / residuals.length;
    final suggested = const AppSettings()
        .withReserveCorrection(reserveCorrection + mean)
        .reserveCorrection;
    if ((suggested - reserveCorrection).abs() < calibrationMinShift) {
      return null;
    }
    final direction = mean > 0 ? tr('więcej', 'more') : tr('mniej', 'fewer');
    return AssistantSignal(
      kind: SignalKind.calibration,
      message: tr(
        'W ${residuals.length} seriach do upadku wyszło średnio o '
            '${_oneDecimal(mean.abs())} powt. $direction, niż wynika '
            'z wpisywanych RIR. Poprawka RIR ${_signed(suggested)} zamiast '
            '${_signed(reserveCorrection)} lepiej by pasowała.',
        '${residuals.length} sets to failure had on average '
            '${_oneDecimal(mean.abs())} reps $direction than the entered RIR '
            'suggests. An RIR adjustment of ${_signed(suggested)} '
            'instead of ${_signed(reserveCorrection)} would fit better.',
      ),
      suggestedCorrection: suggested,
    );
  }

  /// Średnia różnica wpisanego RIR i RIR z planu w treningu; `null`, gdy
  /// mniej niż 2 serie mają obie wartości. Serie w drodze do najcięższej się
  /// nie liczą, bo daleko od upadku RIR trudno ocenić.
  static double? _reserveShortfall(ExerciseEntry entry) {
    final log = entry.log;
    final exercise = log.exercise;
    if (exercise == null) return null;
    final differences = [
      for (final (index, result) in log.results.indexed)
        if (!result.toFailure && log.setNumber(index) > exercise.setsBeforeTop)
          if ((result.reserve, exercise.reserveForSet(log.setNumber(index) - 1))
              case (final reported?, final planned?))
            reported - planned,
    ];
    if (differences.length < 2) return null;
    return differences.reduce((a, b) => a + b) / differences.length;
  }

  /// 1RM z samej serii [sample], z krzywą i poprawką z [curve].
  static double _singleEstimate(StrengthSample sample, StrengthState curve) =>
      StrengthState.fromSet(
        sample.loadKg,
        sample.reps,
        reserve: sample.toFailure
            ? null
            : sample.reportedReserve ?? sample.plannedReserve ?? 0,
        curve: curve,
      ).oneRepMaxKg;

  static String _oneDecimal(double value) =>
      formatWeight((value * 10).round() / 10);

  static String _percent(double fraction) => _oneDecimal(fraction * 100);

  static String _signed(double correction) => '+${formatWeight(correction)}';
}
