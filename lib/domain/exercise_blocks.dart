import 'dart:math';

import 'exercise.dart';
import 'language.dart';
import 'list_editing.dart';

/// Zakres indeksów bloku; [end] wskazuje pierwsze ćwiczenie za nim.
typedef BlockRange = ({int start, int end});

/// Bloki na liście ćwiczeń, czyli sąsiednie ćwiczenia z tą samą nazwą bloku.
/// W części głównej taki blok to superseria.
extension ExerciseBlocks on List<Exercise> {
  /// Blok, do którego należy ćwiczenie [index]. Ćwiczenie bez bloku tworzy
  /// zakres z samym sobą.
  BlockRange blockAt(int index) {
    final group = this[index].group;
    var start = index;
    var end = index + 1;
    if (group != null) {
      while (start > 0 && this[start - 1].group == group) {
        start--;
      }
      while (end < length && this[end].group == group) {
        end++;
      }
    }
    return (start: start, end: end);
  }

  /// Superserie z ćwiczeniem o większej liczbie serii na początku. Przy
  /// nierównych seriach kolejność wychodzi wtedy A, B, A, B, A; odwrotnie
  /// drugie ćwiczenie zostałoby na koniec samo. Ćwiczenia o tej samej
  /// liczbie serii zostają w swojej kolejności.
  List<Exercise> withSupersetsOrdered() {
    final ordered = <Exercise>[];
    var index = 0;
    while (index < length) {
      final block = blockAt(index);
      final members = [...getRange(block.start, block.end).indexed]
        ..sort((a, b) {
          final bySets = b.$2.sets.compareTo(a.$2.sets);
          return bySets != 0 ? bySets : a.$1.compareTo(b.$1);
        });
      ordered.addAll(members.map((member) => member.$2));
      index = block.end;
    }
    return ordered;
  }

  /// Opis superserii, w której liczba serii różni się o więcej niż 1,
  /// w pierwszym tygodniu albo po którejś ze zmian tygodniowych; `null`, gdy
  /// takiej nie ma. Przy większej różnicy jedno ćwiczenie zostawałoby na
  /// koniec samo przez kilka serii.
  String? get supersetSetsProblem {
    final weeks = {
      1,
      for (final exercise in this)
        for (final change in exercise.changes) change.fromWeek,
    };
    for (final week in weeks) {
      final problem = [for (final exercise in this) exercise.inWeek(week)]
          ._setsProblem;
      if (problem != null) return problem;
    }
    return null;
  }

  String? get _setsProblem {
    var index = 0;
    while (index < length) {
      final block = blockAt(index);
      final members = getRange(block.start, block.end).toList();
      final sets = members.map((exercise) => exercise.sets);
      if (sets.reduce(max) - sets.reduce(min) > 1) {
        return tr(
          'Superseria „${members.first.group}”: liczba serii może się '
              'różnić najwyżej o 1 (${[for (final exercise in members) '${exercise.name}: ${exercise.sets}'].join(', ')}).',
          'Superset “${members.first.group}”: the number of sets may '
              'differ by at most 1 '
              '(${[for (final exercise in members) '${exercise.name}: ${exercise.sets}'].join(', ')}).',
        );
      }
      index = block.end;
    }
    return null;
  }

  /// Nadaje nazwę całemu blokowi; `null` rozłącza go na osobne ćwiczenia.
  List<Exercise> withBlockNamed(BlockRange block, String? name) => [
    for (final (index, exercise) in indexed)
      index >= block.start && index < block.end
          ? exercise.withGroup(name)
          : exercise,
  ];

  /// Łączy ćwiczenie [index] z następnym, razem z ich dotychczasowymi blokami.
  List<Exercise> joinedWithNext(int index, String name) => withBlockNamed((
    start: blockAt(index).start,
    end: blockAt(index + 1).end,
  ), name);

  /// Wyjmuje ćwiczenie z bloku i stawia je tuż za nim, żeby nie rozdzieliło
  /// pozostałych.
  List<Exercise> takenOutOfBlock(int index) {
    final last = blockAt(index).end - 1;
    return withReplaced(
      index,
      this[index].withGroup(null),
    ).withMoved(index, last);
  }

  /// Zamienia blok miejscami z tym, co stoi tuż przed nim.
  List<Exercise> withBlockMovedUp(BlockRange block) {
    final previous = blockAt(block.start - 1);
    return [
      ...take(previous.start),
      ...getRange(block.start, block.end),
      ...getRange(previous.start, previous.end),
      ...skip(block.end),
    ];
  }

  /// Przenosi ćwiczenie i dopasowuje jego blok do nowego miejsca: upuszczone
  /// w środku bloku dołącza do niego, a odstawione z dala go opuszcza.
  /// Ćwiczenie, które nie może być w bloku, staje tuż za nim.
  List<Exercise> withMovedAmongBlocks(int from, int to) {
    final wasAlone = blockAt(from).end - blockAt(from).start == 1;
    final moved = withMoved(from, to);
    final before = to > 0 ? moved[to - 1].group : null;
    final after = to < length - 1 ? moved[to + 1].group : null;
    final group = moved[to].group;
    if (before != null && before == after) {
      if (!moved[to].canBeGrouped) {
        return moved.withMoved(to, moved.blockAt(to + 1).end - 1);
      }
      return moved.withReplaced(to, moved[to].withGroup(before));
    }
    final isNextToOwnBlock = group == before || group == after;
    return group == null || isNextToOwnBlock || wasAlone
        ? moved
        : moved.withReplaced(to, moved[to].withGroup(null));
  }
}
