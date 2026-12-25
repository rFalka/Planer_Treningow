import 'endurance_protocol.dart';
import 'errors.dart';
import 'formatting.dart';
import 'int_range.dart';
import 'language.dart';
import 'set_pattern/set_pattern.dart';
import 'set_result.dart';
import 'side_sets.dart';
import 'technique/technique.dart';

/// Część celu serii, którą może zmienić [WeekChange]. Każde ćwiczenie ma tylko
/// niektóre z nich.
enum GoalPart { range, duration, intervals, technique, pattern, total }

/// Zmiana ćwiczenia od wybranego tygodnia bloku, np. „od tygodnia 3: 3
/// serie”. Obowiązuje do końca bloku albo do następnej zmiany tego samego
/// pola; pola, których nie podaje, zostają jak wcześniej.
///
/// W treningu wytrzymałościowym zmienia się tylko część główna protokołu.
class WeekChange {
  WeekChange({
    required this.fromWeek,
    int? sets,
    this.sideSets,
    this.range,
    this.duration,
    List<int>? reserveTargets,
    Set<int> amrapSets = const {},
    List<ProtocolPart>? intervals,
    this.technique,
    this.pattern,
    this.total,
  }) : sets = sideSets?.most ?? sets,
       reserveTargets = reserveTargets == null
           ? null
           : List.unmodifiable(reserveTargets),
       amrapSets = Set.unmodifiable(amrapSets),
       intervals = intervals == null ? null : List.unmodifiable(intervals) {
    if (fromWeek < 2) {
      throw ValidationException(
        tr(
          'Zmiana może zaczynać się najwcześniej w 2. tygodniu bloku.',
          'A change can start in week 2 of the block at the earliest.',
        ),
      );
    }
    if (isEmpty) {
      throw ValidationException(
        tr(
          'Zmiana tygodnia niczego nie zmienia.',
          'The weekly change changes nothing.',
        ),
      );
    }
  }

  /// Tydzień bloku, od którego obowiązuje; pierwszy tydzień bloku to 1.
  final int fromWeek;

  final int? sets;

  /// Różna liczba serii na stronę; `null` przy podanym [sets] zrównuje
  /// strony.
  final SideSets? sideSets;

  /// Nowa liczba serii strony [side]; `null`, gdy się nie zmienia.
  int? setsOn(Side side) => sideSets?.of(side) ?? sets;

  /// Powtórzenia, a w ćwiczeniu na dystans długości toru.
  final IntRange? range;

  /// Czas serii w ćwiczeniu na czas.
  final Duration? duration;

  /// RIR/SIR jak w ćwiczeniu; `null` zostawia dotychczasowy.
  final List<int>? reserveTargets;

  /// Serie AMRAP z [reserveTargets].
  final Set<int> amrapSets;

  /// Część główna protokołu w treningu wytrzymałościowym.
  final List<ProtocolPart>? intervals;

  /// Ta sama technika z nowymi liczbami, np. klaster 3 + 3 + 3 zamiast
  /// 2 + 2 + 2.
  final Technique? technique;

  /// Ten sam układ serii z nowymi liczbami. Zakres [range] dotyczy wtedy
  /// najcięższej, a [sets] wszystkich.
  final SetPattern? pattern;

  /// Suma powtórzeń do zrobienia w najwyżej [sets] seriach.
  final int? total;

  /// Części celu, które ta zmiana podaje.
  Set<GoalPart> get goalParts => {
    if (range != null) GoalPart.range,
    if (duration != null) GoalPart.duration,
    if (intervals != null) GoalPart.intervals,
    if (technique != null) GoalPart.technique,
    if (pattern != null) GoalPart.pattern,
    if (total != null) GoalPart.total,
  };

  bool get isEmpty =>
      sets == null && reserveTargets == null && goalParts.isEmpty;

  /// RIR/SIR jak w planie, np. „4-3”.
  String? get reserveText => switch (reserveTargets) {
    final targets? => formatReserve(targets, amrapSets),
    null => null,
  };

  /// Co się zmienia, np. „3 serie, 4 powt., RIR 4-3”. [measure] mówi, czy
  /// zakres to powtórzenia, czy długości toru, i jak nazywa się zapas.
  String describe({Measure measure = Measure.reps}) => [
    if ((total, sets) case (final total?, final sets?))
      formatWithinSets(formatReps(total), sets)
    else if (total case final total?)
      tr('${formatReps(total)} łącznie', '${formatReps(total)} in total')
    else if (sideSets case final sideSets?)
      tr('serie $sideSets', 'sets $sideSets')
    else if ((sets, pattern) case (final sets?, final BackOff backOff))
      tr(
        'serie ${backOff.topSets} + ${sets - backOff.topSets}',
        'sets ${backOff.topSets} + ${sets - backOff.topSets}',
      )
    else if (sets case final sets?)
      countOf(
        sets,
        tr('seria', 'set'),
        tr('serie', 'sets'),
        tr('serii', 'sets'),
      ),
    if ((range, pattern) case (final range?, final Pyramid pyramid)) ...[
      pyramid.describe(pyramid.setCount, range).join(' + '),
      if (pyramid.reserveText.isNotEmpty) 'RIR ${pyramid.reserveText}',
    ] else if (range case final range?)
      measure.formatRange(range),
    if (pattern case final BackOff backOff)
      tr('lżejsze ${backOff.goal}', 'back-off ${backOff.goal}'),
    if (duration case final duration?) formatDuration(duration),
    if (technique case final technique?) ...[technique.goal, ?technique.detail],
    if (reserveText case final text?)
      text.isEmpty
          ? tr('bez ${measure.reserveLabel}', 'no ${measure.reserveLabel}')
          : '${measure.reserveLabel} $text',
    if (intervals case final intervals?) formatParts(intervals, isMain: true),
  ].join(', ');

  /// Ta sama zmiana bez celu serii, gdy ćwiczenie zmienia rodzaj; `null`, gdy
  /// nic więcej nie zmieniała.
  WeekChange? withoutAmount() => sets == null && reserveTargets == null
      ? null
      : WeekChange(
          fromWeek: fromWeek,
          sets: sets,
          sideSets: sideSets,
          reserveTargets: reserveTargets,
          amrapSets: amrapSets,
        );

  /// Ta sama zmiana dla ćwiczenia bez podziału na strony.
  WeekChange withoutSides() => sideSets == null
      ? this
      : WeekChange(
          fromWeek: fromWeek,
          sets: sets,
          range: range,
          duration: duration,
          reserveTargets: reserveTargets,
          amrapSets: amrapSets,
          technique: technique,
          pattern: pattern,
          total: total,
        );

  /// Ta sama zmiana od innego tygodnia.
  WeekChange startingAt(int week) => WeekChange(
    fromWeek: week,
    sets: sets,
    sideSets: sideSets,
    range: range,
    duration: duration,
    reserveTargets: reserveTargets,
    amrapSets: amrapSets,
    intervals: intervals,
    technique: technique,
    pattern: pattern,
    total: total,
  );
}
