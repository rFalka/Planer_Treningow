import '../errors.dart';
import '../formatting.dart';
import '../int_range.dart';
import '../language.dart';
import 'set_pattern.dart';

/// Seria piramidy w trakcie wpisywania: powtórzenia, procent top setu i RIR
/// w trzech komórkach. Niezmienna, tak jak szkic serii rozgrzewkowej.
class PatternSetDraft {
  PatternSetDraft({this.reps = '', this.percent = '', this.reserve = ''})
    : id = Object();

  PatternSetDraft._(this.id, this.reps, this.percent, this.reserve);

  factory PatternSetDraft.of(PatternSet set) => PatternSetDraft(
    reps: _formatRange(set.reps),
    percent: formatPercent(set.share),
    reserve: set.reserveText ?? '',
  );

  /// Ten sam po każdej zmianie, żeby lista na ekranie wiedziała, który to
  /// wiersz.
  final Object id;

  /// Powtórzenia, np. „8” albo „6-8”.
  final String reps;

  /// Procent ciężaru top setu.
  final String percent;

  /// RIR, „A” w serii do upadku albo pusty tekst, gdy plan go nie podaje.
  final String reserve;

  PatternSetDraft copyWith({String? reps, String? percent, String? reserve}) =>
      PatternSetDraft._(
        id,
        reps ?? this.reps,
        percent ?? this.percent,
        reserve ?? this.reserve,
      );

  static String _formatRange(IntRange range) =>
      range.min == range.max ? '${range.min}' : '${range.min}-${range.max}';

  static IntRange readReps(String text) {
    try {
      final range = IntRange.parse(text);
      if (range.max <= 99) return range;
    } on ValidationException {
      // Komórka jest wąska, więc wystarczy krótki komunikat.
    }
    throw CellException(tr('Np. 8 albo 6-8.', 'E.g. 8 or 6-8.'));
  }

  static double readShare(String text) {
    final percent = double.tryParse(text.trim().replaceFirst(',', '.'));
    if (percent == null ||
        !(percent >= PatternSet.minShare * 100 && percent <= 100)) {
      throw CellException(tr('Od 10 do 100%.', '10 to 100%.'));
    }
    return (percent * 10).round() / 1000;
  }

  /// RIR z komórki: liczba, `null` przy pustej i 0 w serii do upadku.
  static int? readReserve(String text) => text == 'A' ? 0 : int.tryParse(text);

  bool get isAmrap => reserve == 'A';

  PatternSet read() => PatternSet(
    reps: readReps(reps),
    share: readShare(percent),
    reserve: readReserve(reserve),
    isAmrap: isAmrap,
  );

  @override
  String toString() => '$reps $percent% $reserve';
}

/// Piramida w trakcie wpisywania. Top set nie ma procentu, bo to z niego
/// liczą się pozostałe serie.
class PyramidDraft {
  const PyramidDraft({
    required this.before,
    required this.top,
    required this.after,
  });

  factory PyramidDraft.of(Pyramid pyramid, IntRange topReps) => PyramidDraft(
    before: pyramid.before.map(PatternSetDraft.of).toList(),
    top: PatternSetDraft.of(
      PatternSet(
        reps: topReps,
        reserve: pyramid.topReserve,
        isAmrap: pyramid.isTopAmrap,
      ),
    ),
    after: pyramid.after.map(PatternSetDraft.of).toList(),
  );

  final List<PatternSetDraft> before;
  final PatternSetDraft top;
  final List<PatternSetDraft> after;

  int get setCount => before.length + 1 + after.length;

  PyramidDraft copyWith({
    List<PatternSetDraft>? before,
    PatternSetDraft? top,
    List<PatternSetDraft>? after,
  }) => PyramidDraft(
    before: before ?? this.before,
    top: top ?? this.top,
    after: after ?? this.after,
  );

  /// Udziały ciężaru kolejnych serii do rysunku; `null` w komórce, której nie
  /// da się odczytać.
  List<double?> get shares => [
    for (final set in before) _shareOrNull(set),
    1,
    for (final set in after) _shareOrNull(set),
  ];

  static double? _shareOrNull(PatternSetDraft set) {
    try {
      return PatternSetDraft.readShare(set.percent);
    } on ValidationException {
      return null;
    }
  }

  /// Powtórzenia top setu i piramida z komórek. Zgłasza błąd, gdy którejś nie
  /// da się odczytać.
  ({IntRange reps, Pyramid pyramid}) read() => (
    reps: PatternSetDraft.readReps(top.reps),
    pyramid: Pyramid(
      before: [for (final set in before) set.read()],
      topReserve: PatternSetDraft.readReserve(top.reserve),
      isTopAmrap: top.isAmrap,
      after: [for (final set in after) set.read()],
    ),
  );

  @override
  String toString() => [...before, top, ...after].join(', ');
}
