import 'dart:math' as math;

import 'exercise.dart';
import 'formatting.dart';
import 'language.dart';
import 'set_pattern/set_pattern.dart';
import 'set_result.dart';
import 'strength_model.dart';

/// Propozycja na następną serię po serii, która wyszła wyraźnie lżej albo
/// ciężej niż w planie. Użytkownik ją przyjmuje przyciskiem; sama nic nie
/// wpisuje.
class SetCorrection {
  const SetCorrection({
    required this.reason,
    this.weightKg,
    this.reps,
    this._next,
  });

  /// Ciężar do wpisania (w ćwiczeniu z masą ciała samo obciążenie); `null`,
  /// gdy zmienia się tylko cel powtórzeń.
  final double? weightKg;

  /// Cel powtórzeń na następną serię; `null`, gdy zostaje jak w formularzu.
  final int? reps;

  /// Dlaczego, np. „Seria 1: RIR 4 zamiast 2”.
  final String reason;

  /// Początek napisu na przycisku, np. „Następne podejście”.
  String get next => _next ?? tr('Następna seria', 'Next set');
  final String? _next;

  /// Napis na przycisku, np. „Następna seria: 82,5 kg?”.
  String get label {
    final parts = [
      if (weightKg case final kg?) '${formatWeight(kg)} kg',
      if (reps case final reps?) formatReps(reps),
    ];
    return '$next: ${parts.join(', ')}?';
  }
}

/// Korekta ciężaru w trakcie treningu.
///
/// Po pierwszej serii reaguje na różnicę RIR o co najmniej 1, po kolejnych
/// o co najmniej 2, a zawsze na serię poniżej dolnej granicy zakresu.
/// Dzisiejszą siłę liczy z ostatniej serii i krzywej powtórzeń z historii,
/// a ciężar podnosi najwyżej o jeden skok.
class SetCorrector {
  const SetCorrector({this.onlyDown = false});

  /// Tylko lżej, bez propozycji cięższej serii. Tak działa ulga po przerwie:
  /// ciężar jest celowo za lekki, więc duży zapas nie jest niespodzianką.
  final bool onlyDown;

  static const _firstSetThreshold = 1;
  static const _laterSetThreshold = 2;

  /// Propozycja na serię [nextSetIndex] (od zera) po wynikach [today];
  /// `null`, gdy seria poszła zgodnie z planem albo nie ma podstaw.
  ///
  /// [curve] to krzywa z historii ćwiczenia (bez niej krzywa Epleya),
  /// a [bodyWeightKg] dzisiejsza masa ciała w ćwiczeniu z masą ciała.
  SetCorrection? after({
    required StrengthExercise exercise,
    required List<SetResult> today,
    required int nextSetIndex,
    StrengthState? curve,
    double? bodyWeightKg,
  }) {
    final done = nextSetIndex - 1;
    if (done < 0 || nextSetIndex >= exercise.sets || today.isEmpty) {
      return null;
    }
    if (!exercise.tracksWeight || exercise.isAmrapSet(nextSetIndex)) {
      return null;
    }
    // Seria z innym procentem liczy się z najcięższej, więc korekty nie
    // potrzebuje. Tak samo serie w drodze do niej, bo są lekkie z założenia.
    if (exercise.placeOf(nextSetIndex) == SetPlace.before ||
        !exercise.repeatsSet(nextSetIndex)) {
      return null;
    }
    final body = exercise.usesBodyweight ? bodyWeightKg : 0.0;
    if (body == null) return null;
    final set = _weakestOfLastSet(today, exercise);
    if (set == null) return null;
    final weight = set.weightKg;
    if (weight == null || set.value < 1) return null;

    final reps = exercise.repsFor(done);
    final planned = exercise.reserveForSet(done);
    final reported = set.toFailure ? 0 : set.reserve;
    final belowRange =
        set.value < reps.min &&
        (planned == null || reported == null || reported <= planned);
    final difference = planned == null || reported == null
        ? 0
        : reported - planned;
    final threshold = done == 0 ? _firstSetThreshold : _laterSetThreshold;
    if (!belowRange && difference.abs() < threshold) return null;
    if (onlyDown && !belowRange && difference > 0) return null;

    final shape =
        curve ?? const StrengthState(oneRepMaxKg: 1, k: 30, offset: 0);
    final todayState = StrengthState.fromSet(
      weight + body,
      set.value,
      reserve: set.toFailure ? null : reported,
      curve: shape,
    );
    final nextReserve = exercise.reserveForSet(nextSetIndex) ?? planned ?? 0;
    final targetReps =
        exercise.effectiveProgression == ProgressionMode.loadToReserve
        ? reps.max
        : set.value.clamp(reps.min, reps.max);
    final step = exercise.weightStepKg;
    final ideal = todayState.loadFor(targetReps, nextReserve) - body;
    final rounded = math.max(0.0, (ideal / step).roundToDouble() * step);
    final next = math.min(rounded, onlyDown ? weight : weight + step);
    final reason = _reason(done, set, planned, reported, belowRange);

    if ((next - weight).abs() >= step - 1e-9) {
      return SetCorrection(
        reason: reason,
        weightKg: next,
        reps: targetReps == set.value ? null : targetReps,
      );
    }
    // Zmiana mniejsza niż skok: zostaje ciężar, zmienia się cel powtórzeń.
    // Odrobina zapasu, żeby 9,9999… z ułamków nie dało 9.
    final target =
        (todayState.reportedRepsAt(weight + body) - nextReserve + 1e-9)
            .floor()
            .clamp(1, reps.max);
    if (target == set.value) return null;
    return SetCorrection(reason: reason, reps: target);
  }

  /// Wynik ostatniej pełnej serii; w ćwiczeniu jednostronnym słabsza
  /// strona, a gdy następną serię robi już tylko jedna, wynik tej strony.
  static SetResult? _weakestOfLastSet(
    List<SetResult> today,
    StrengthExercise exercise,
  ) {
    if (!exercise.perSide) return today.last;
    if (exercise.pendingSide(today) != null) return null;
    if (exercise.soloSide(today) case final side?) {
      return today.where((result) => result.side == side).lastOrNull;
    }
    final pair = today.sublist(today.length - 2);
    return pair.reduce(
      (a, b) =>
          a.value + (a.reserve ?? 0) <= b.value + (b.reserve ?? 0) ? a : b,
    );
  }

  static String _reason(
    int done,
    SetResult set,
    int? planned,
    int? reported,
    bool belowRange,
  ) {
    final number = tr('Seria ${done + 1}', 'Set ${done + 1}');
    if (belowRange) {
      return tr(
        '$number: ${set.value} powt., poniżej zakresu',
        '$number: ${formatReps(set.value)}, below the range',
      );
    }
    return tr(
      '$number: RIR $reported zamiast $planned',
      '$number: RIR $reported instead of $planned',
    );
  }
}
