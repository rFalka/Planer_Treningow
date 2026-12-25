part of 'set_pattern.dart';

/// Piramida: serie w drodze do najcięższej, top set i lżejsze po nim, np.
/// 8 × 60%, 5 × 75%, 3 × 90%, potem 3–5 powt. i na koniec 6–8 × 90%.
///
/// Każda seria ma własne powtórzenia, procent i RIR, a powtórzenia top setu
/// zna ćwiczenie, tak jak przy [BackOff].
class Pyramid extends SetPattern {
  Pyramid({
    List<PatternSet> before = const [],
    int? topReserve,
    this.isTopAmrap = false,
    List<PatternSet> after = const [],
  }) : before = List.unmodifiable(before),
       after = List.unmodifiable(after),
       topReserve = isTopAmrap ? 0 : topReserve {
    if (before.isEmpty && after.isEmpty) {
      throw ValidationException(
        tr(
          'Piramida ma top set i co najmniej jedną serię przed nim albo po nim.',
          'A pyramid has a top set and at least one set before or after it.',
        ),
      );
    }
    if (setCount > maxSets) {
      throw ValidationException(
        tr(
          'Piramida może mieć najwyżej $maxSets serii.',
          'A pyramid can have at most $maxSets sets.',
        ),
      );
    }
  }

  static const maxSets = 20;

  /// Serie w drodze do top setu, od pierwszej.
  final List<PatternSet> before;

  /// RIR top setu; `null`, gdy plan go nie podaje.
  final int? topReserve;

  /// Czy top set idzie do upadku.
  final bool isTopAmrap;

  /// Lżejsze serie po top secie.
  final List<PatternSet> after;

  @override
  String get name => tr('Piramida', 'Pyramid');

  @override
  String get rules => tr(
    'Coraz cięższe serie prowadzą do najcięższej (top set), a po niej idą '
        'lżejsze. Każda ma swoje powtórzenia i procent ciężaru top setu. '
        'Serie w drodze liczą się z planowanego top setu, a te po nim '
        'z tego, który naprawdę wyszedł. O podniesieniu ciężaru decyduje '
        'tylko top set.',
    'Heavier and heavier sets lead to the heaviest one (the top set), then '
        'lighter ones follow. Each has its own reps and percentage of the top '
        'set’s weight. The sets on the way up come from the planned top set, '
        'those after it from the one you actually did. Only the top set '
        'decides when the weight goes up.',
  );

  @override
  int get setCount => before.length + 1 + after.length;

  PatternSet _top(IntRange reps) =>
      PatternSet(reps: reps, reserve: topReserve, isAmrap: isTopAmrap);

  @override
  List<PlacedSet> layout(int sets, IntRange topReps) => [
    for (final set in before) (place: SetPlace.before, set: set),
    (place: SetPlace.top, set: _top(topReps)),
    for (final set in after) (place: SetPlace.after, set: set),
  ];

  @override
  List<String> describe(int sets, IntRange topReps) => [
    if (before.isNotEmpty) _list(before),
    formatReps(topReps),
    if (after.isNotEmpty) _list(after),
  ];

  @override
  String summarize(IntRange topReps) {
    final sets = countOf(
      setCount,
      tr('seria', 'set'),
      tr('serie', 'sets'),
      tr('serii', 'sets'),
    );
    return tr(
      '$sets, top set ${formatReps(topReps)}',
      '$sets, top set ${formatReps(topReps)}',
    );
  }

  /// Np. „8 × 60%, 5 × 75%”.
  static String _list(List<PatternSet> sets) => sets
      .map((set) => '${set.reps} × ${formatPercent(set.share)}%')
      .join(', ');

  /// RIR wszystkich serii, np. „5-4-1-2”, a gdy plan podaje go tylko dla
  /// niektórych, RIR top setu.
  @override
  String get reserveText {
    final top = isTopAmrap ? 'A' : topReserve?.toString();
    final all = [
      for (final set in before) set.reserveText,
      top,
      for (final set in after) set.reserveText,
    ];
    if (!all.contains(null)) return all.join('-');
    return top == null ? '' : tr('$top w top secie', '$top in the top set');
  }

  @override
  String labelOf(SetPlace place) => switch (place) {
    SetPlace.before => tr('w górę', 'going up'),
    SetPlace.top => 'top set',
    SetPlace.after => tr('po top secie', 'after the top set'),
  };

  /// Ubywa serii po top secie, od ostatniej. Te przed nim zostają, bo
  /// przygotowują do najcięższej, tak jak serie rozgrzewkowe.
  @override
  Pyramid withSets(int sets) => _copy(
    after: after
        .take(math.max(before.isEmpty ? 1 : 0, sets - before.length - 1))
        .toList(),
  );

  @override
  Pyramid withReserve(int Function(int reserve, bool wasAmrap) change) {
    PatternSet changed(PatternSet set) => set.withReserve(
      set.reserve == null ? null : change(set.reserve!, set.isAmrap),
    );
    return Pyramid(
      before: before.map(changed).toList(),
      topReserve: topReserve == null ? null : change(topReserve!, isTopAmrap),
      after: after.map(changed).toList(),
    );
  }

  Pyramid _copy({required List<PatternSet> after}) => Pyramid(
    before: before,
    topReserve: topReserve,
    isTopAmrap: isTopAmrap,
    after: after,
  );

  /// Serie muszą stać na tych samych miejscach. Po top secie może ich być
  /// mniej albo więcej, jak w każdym ćwiczeniu.
  @override
  bool isComparableWith(SetPattern other) =>
      other is Pyramid &&
      other.before.length == before.length &&
      _haveSameReps(before, other.before) &&
      _haveSameReps(after, other.after);

  static bool _haveSameReps(List<PatternSet> a, List<PatternSet> b) => [
    for (var index = 0; index < math.min(a.length, b.length); index++)
      a[index].reps == b[index].reps,
  ].every((isSame) => isSame);

  @override
  bool operator ==(Object other) =>
      other is Pyramid &&
      other.topReserve == topReserve &&
      other.isTopAmrap == isTopAmrap &&
      _areEqual(other.before, before) &&
      _areEqual(other.after, after);

  static bool _areEqual(List<PatternSet> a, List<PatternSet> b) =>
      a.length == b.length &&
      a.indexed.every((entry) => entry.$2 == b[entry.$1]);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(before),
    topReserve,
    isTopAmrap,
    Object.hashAll(after),
  );
}
