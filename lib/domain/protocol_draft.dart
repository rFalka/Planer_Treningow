import 'endurance_protocol.dart';
import 'errors.dart';
import 'intensity.dart';
import 'language.dart';
import 'length_cell.dart';
import 'plan_block.dart';
import 'week_change.dart';

// Protokół w trakcie wpisywania. Każda komórka kreatora ma tu swoje miejsce,
// także pusta i błędna. Obiekty są niezmienne: zmiana komórki to nowy szkic,
// więc tygodnie mogą dzielić tę samą część główną, a cofnięcie to powrót do
// poprzedniego szkicu.

/// Odcinek w dwóch komórkach: długość i intensywność.
class SegmentDraft {
  SegmentDraft({
    this.length = const LengthCell.empty(),
    this.intensity,
    this.isRest = false,
  }) : id = Object();

  SegmentDraft._(this.id, this.length, this.intensity, {required this.isRest});

  /// Ten sam po każdej zmianie, żeby lista na ekranie wiedziała, który to
  /// wiersz.
  final Object id;
  final LengthCell length;
  final Intensity? intensity;

  /// Czy to przerwa między odcinkami.
  final bool isRest;

  SegmentDraft withLength(LengthCell length) =>
      SegmentDraft._(id, length, intensity, isRest: isRest);

  SegmentDraft withIntensity(Intensity? intensity) =>
      SegmentDraft._(id, length, intensity, isRest: isRest);

  Segment read() => (length: length.read(), intensity: intensity);

  @override
  String toString() => '$length $intensity${isRest ? ' rest' : ''}';
}

/// Element części głównej w trakcie wpisywania.
sealed class PartDraft {
  PartDraft._(this.id);

  factory PartDraft.of(ProtocolPart part) => switch (part) {
    IntervalPart() => IntervalDraft.of(part),
    SequencePart() => SequenceDraft.of(part),
    RestPart(:final length, :final intensity) => RestDraft(
      SegmentDraft(length: LengthCell.of(length), intensity: intensity),
    ),
  };

  /// Ten sam po każdej zmianie, tak jak [SegmentDraft.id].
  final Object id;

  /// Nazwa układu, np. „Równe interwały”.
  String get name;

  /// Element z komórek; [ValidationException], gdy czegoś w nich brakuje.
  ProtocolPart read();

  /// Taki sam element jako osobna pozycja na liście.
  PartDraft copy();

  static int _readCount(String text) {
    final count = int.tryParse(text.trim());
    if (count == null || count < 1 || count > ProtocolPart.maxIntervals) {
      throw CellException(
        tr(
          'Od 1 do ${ProtocolPart.maxIntervals}.',
          '1 to ${ProtocolPart.maxIntervals}.',
        ),
      );
    }
    return count;
  }

  /// Sprawdza liczbę powtórzeń albo serii z komórki.
  static void checkCount(String text) => _readCount(text);

  /// Przerwa z komórek; pusta długość znaczy, że jej nie ma.
  static Segment? _readRest(SegmentDraft rest) =>
      rest.length.isEmpty ? null : rest.read();

  static SegmentDraft _restOf(Segment? rest) => SegmentDraft(
    length: rest == null
        ? const LengthCell.empty()
        : LengthCell.of(rest.length),
    intensity: rest?.intensity,
    isRest: true,
  );
}

/// Układ odcinków o jednej intensywności. Decyduje o nazwie i o tym, które
/// komórki widać.
enum IntervalLayout { continuous, equal, pyramid, sets }

/// Odcinki o jednej intensywności: od ciągłego wysiłku po serie interwałów.
class IntervalDraft extends PartDraft {
  IntervalDraft({
    required this.layout,
    required List<LengthCell> lengths,
    this.intensity = const TargetIntensity(),
    this.repeats = '1',
    this.rounds = '1',
    SegmentDraft? rest,
    SegmentDraft? roundRest,
    Object? id,
  }) : lengths = List.unmodifiable(lengths),
       rest = rest ?? SegmentDraft(isRest: true),
       roundRest = roundRest ?? SegmentDraft(isRest: true),
       super._(id ?? Object());

  factory IntervalDraft.of(IntervalPart part) => IntervalDraft(
    layout: part.rounds > 1
        ? IntervalLayout.sets
        : part.lengths.length > 1
        ? IntervalLayout.pyramid
        : part.repeats > 1
        ? IntervalLayout.equal
        : IntervalLayout.continuous,
    lengths: _cellsOf(part.lengths),
    intensity: part.intensity ?? const TargetIntensity(),
    repeats: '${part.repeats}',
    rounds: '${part.rounds}',
    rest: PartDraft._restOf(part.recovery),
    roundRest: PartDraft._restOf(part.roundRecovery),
  );

  /// Komórki piramidy mają wspólną jednostkę, bo stoi przy nich raz.
  static List<LengthCell> _cellsOf(List<SegmentLength> lengths) {
    final cells = [for (final length in lengths) LengthCell.of(length)];
    if (cells.every((cell) => cell.unit == cells.first.unit)) return cells;
    if (!lengths.first.isTimed) {
      return [
        for (final length in lengths)
          LengthCell('${length.meters}', LengthUnit.meters),
      ];
    }
    return [
      for (final length in lengths)
        LengthCell('${length.duration!.inSeconds}', LengthUnit.seconds),
    ];
  }

  final IntervalLayout layout;

  /// Długości odcinków; więcej niż jedna to stopnie piramidy.
  final List<LengthCell> lengths;
  final Intensity intensity;
  final String repeats;
  final String rounds;
  final SegmentDraft rest;
  final SegmentDraft roundRest;

  bool get hasRounds => layout == IntervalLayout.sets;

  /// Piramida zwykle jest jedna, więc krotność widać tylko, gdy plan ją ma.
  bool get hasRepeats => switch (layout) {
    IntervalLayout.equal => true,
    IntervalLayout.sets => lengths.length == 1 || repeats != '1',
    IntervalLayout.pyramid => repeats != '1',
    IntervalLayout.continuous => false,
  };

  bool get hasSteps => layout == IntervalLayout.pyramid || lengths.length > 1;

  bool get hasRest => layout != IntervalLayout.continuous;

  LengthUnit get unit => lengths.first.unit;

  @override
  String get name => switch (layout) {
    IntervalLayout.continuous => tr('Ciągły wysiłek', 'Continuous effort'),
    IntervalLayout.equal when unit.isTime => tr(
      'Równe interwały',
      'Equal intervals',
    ),
    IntervalLayout.equal => tr('Interwały na dystans', 'Distance intervals'),
    IntervalLayout.pyramid => tr('Piramida', 'Pyramid'),
    IntervalLayout.sets => tr('Serie interwałów', 'Sets of intervals'),
  };

  IntervalDraft copyWith({
    List<LengthCell>? lengths,
    Intensity? intensity,
    String? repeats,
    String? rounds,
    SegmentDraft? rest,
    SegmentDraft? roundRest,
  }) => _with(
    id,
    lengths: lengths,
    intensity: intensity,
    repeats: repeats,
    rounds: rounds,
    rest: rest,
    roundRest: roundRest,
  );

  IntervalDraft _with(
    Object id, {
    List<LengthCell>? lengths,
    Intensity? intensity,
    String? repeats,
    String? rounds,
    SegmentDraft? rest,
    SegmentDraft? roundRest,
  }) => IntervalDraft(
    id: id,
    layout: layout,
    lengths: lengths ?? this.lengths,
    intensity: intensity ?? this.intensity,
    repeats: repeats ?? this.repeats,
    rounds: rounds ?? this.rounds,
    rest: rest ?? this.rest,
    roundRest: roundRest ?? this.roundRest,
  );

  /// Ta sama jednostka we wszystkich stopniach piramidy.
  IntervalDraft withUnit(LengthUnit unit) =>
      copyWith(lengths: [for (final length in lengths) length.withUnit(unit)]);

  @override
  IntervalDraft copy() => _with(Object());

  @override
  IntervalPart read() => IntervalPart(
    lengths: [for (final length in lengths) length.read()],
    intensity: intensity,
    repeats: hasRepeats ? PartDraft._readCount(repeats) : 1,
    rounds: hasRounds ? PartDraft._readCount(rounds) : 1,
    recovery: hasRest ? PartDraft._readRest(rest) : null,
    roundRecovery: hasRounds ? PartDraft._readRest(roundRest) : null,
  );

  @override
  String toString() =>
      '${layout.name} $rounds $repeats ${lengths.join('-')} $intensity / $rest '
      '/ $roundRest';
}

/// Układ odcinków o różnej intensywności; decyduje o nazwie.
enum SequenceLayout { changing, rising, varied }

/// Odcinki, z których każdy ma własny wiersz, a między nimi może być przerwa.
class SequenceDraft extends PartDraft {
  SequenceDraft({
    required this.layout,
    required List<SegmentDraft> stages,
    this.repeats = '1',
    this.rounds = '1',
    SegmentDraft? rest,
    SegmentDraft? roundRest,
    Object? id,
  }) : stages = List.unmodifiable(stages),
       rest = rest ?? SegmentDraft(isRest: true),
       roundRest = roundRest ?? SegmentDraft(isRest: true),
       super._(id ?? Object());

  factory SequenceDraft.of(SequencePart part) => SequenceDraft(
    layout: _layoutOf(part),
    stages: [
      for (final stage in part.stages)
        SegmentDraft(
          length: LengthCell.of(stage.length),
          intensity: stage.isRest
              ? stage.intensity
              : stage.intensity ?? const TargetIntensity(),
          isRest: stage.isRest,
        ),
    ],
    repeats: '${part.repeats}',
    rounds: '${part.rounds}',
    rest: PartDraft._restOf(part.recovery),
    roundRest: PartDraft._restOf(part.roundRecovery),
  );

  static SequenceLayout _layoutOf(SequencePart part) {
    if (part.stages.any((stage) => stage.isRest)) return SequenceLayout.varied;
    if (part.repeats * part.rounds > 1) return SequenceLayout.changing;
    final levels = [for (final step in part.steps(StepRole.work)) step.level];
    final isRising = [
      for (var index = 1; index < levels.length; index++)
        levels[index] >= levels[index - 1],
    ].every((rises) => rises);
    return isRising ? SequenceLayout.rising : SequenceLayout.changing;
  }

  final SequenceLayout layout;
  final List<SegmentDraft> stages;
  final String repeats;
  final String rounds;
  final SegmentDraft rest;
  final SegmentDraft roundRest;

  /// Przerwa i serie mają sens dopiero przy kilku powtórzeniach.
  bool get isRepeated => _isMany(repeats);
  bool get hasRoundRest => isRepeated && _isMany(rounds);

  static bool _isMany(String text) => (int.tryParse(text.trim()) ?? 1) > 1;

  @override
  String get name => switch (layout) {
    SequenceLayout.changing => tr('Zmienne tempo', 'Changing pace'),
    SequenceLayout.rising => tr('Narastający wysiłek', 'Rising effort'),
    SequenceLayout.varied => tr('Różne interwały', 'Mixed intervals'),
  };

  SequenceDraft copyWith({
    List<SegmentDraft>? stages,
    String? repeats,
    String? rounds,
    SegmentDraft? rest,
    SegmentDraft? roundRest,
  }) => _with(
    id,
    stages: stages,
    repeats: repeats,
    rounds: rounds,
    rest: rest,
    roundRest: roundRest,
  );

  SequenceDraft _with(
    Object id, {
    List<SegmentDraft>? stages,
    String? repeats,
    String? rounds,
    SegmentDraft? rest,
    SegmentDraft? roundRest,
  }) => SequenceDraft(
    id: id,
    layout: layout,
    stages: stages ?? this.stages,
    repeats: repeats ?? this.repeats,
    rounds: rounds ?? this.rounds,
    rest: rest ?? this.rest,
    roundRest: roundRest ?? this.roundRest,
  );

  @override
  SequenceDraft copy() => _with(Object());

  @override
  SequencePart read() => SequencePart(
    stages: [
      for (final stage in stages)
        Stage(
          stage.length.read(),
          intensity: stage.intensity,
          isRest: stage.isRest,
        ),
    ],
    repeats: PartDraft._readCount(repeats),
    rounds: isRepeated ? PartDraft._readCount(rounds) : 1,
    recovery: isRepeated ? PartDraft._readRest(rest) : null,
    roundRecovery: hasRoundRest ? PartDraft._readRest(roundRest) : null,
  );

  @override
  String toString() =>
      '${layout.name} $rounds $repeats (${stages.join(' + ')}) / $rest '
      '/ $roundRest';
}

/// Przerwa między elementami.
class RestDraft extends PartDraft {
  RestDraft(this.segment, {Object? id}) : super._(id ?? Object());

  final SegmentDraft segment;

  @override
  String get name => tr('Przerwa', 'Recovery');

  RestDraft withSegment(SegmentDraft segment) => RestDraft(segment, id: id);

  @override
  RestDraft copy() => RestDraft(segment);

  @override
  RestPart read() {
    final (:length, :intensity) = segment.read();
    return RestPart(length, intensity: intensity);
  }

  @override
  String toString() => 'rest $segment';
}

/// Część główna w kolejnych tygodniach bloku.
///
/// Pamięta tylko tygodnie z własną wersją. Pozostałe mają tę z ostatniego
/// takiego tygodnia przed nimi, więc zmiana od razu przechodzi na dalsze.
class WeeklyDraft {
  WeeklyDraft(
    List<PartDraft> first, [
    Map<int, List<PartDraft>> later = const {},
  ]) : this._({1: first, ...later});

  WeeklyDraft._(Map<int, List<PartDraft>> versions)
    : _versions = Map.unmodifiable({
        for (final week in versions.keys.toList()..sort())
          week: List<PartDraft>.unmodifiable(versions[week]!),
      });

  /// Szkic z protokołu i jego zmian. Zmiany spoza bloku o [weeks] tygodniach
  /// pomija, bo i tak by nie obowiązywały.
  factory WeeklyDraft.of(
    List<ProtocolPart> first,
    Iterable<WeekChange> changes, {
    required int weeks,
  }) => WeeklyDraft(_draftsOf(first), {
    for (final change in changes)
      if (change.intervals case final parts? when change.fromWeek <= weeks)
        change.fromWeek: _draftsOf(parts),
  });

  static List<PartDraft> _draftsOf(List<ProtocolPart> parts) => [
    for (final part in parts) PartDraft.of(part),
  ];

  /// Klucz to tydzień bloku, od 1. Pierwszy jest zawsze.
  final Map<int, List<PartDraft>> _versions;

  /// Tygodnie, od których zaczyna się własna wersja.
  Iterable<int> get starts => _versions.keys;

  /// Tydzień, z którego pochodzi część główna tygodnia [week].
  int sourceOf(int week) => starts.lastWhere((start) => start <= week);

  bool isOwn(int week) => _versions.containsKey(week);

  List<PartDraft> inWeek(int week) => _versions[sourceOf(week)]!;

  /// Nowa część główna od tygodnia [week] do następnego z własną wersją. Gdy
  /// jest taka sama jak w poprzednim tygodniu, tydzień własnej już nie ma.
  WeeklyDraft withWeek(int week, List<PartDraft> parts) {
    final versions = {..._versions, week: parts};
    if (week > 1 && '${inWeek(week - 1)}' == '$parts') versions.remove(week);
    return WeeklyDraft._(versions);
  }

  /// Tydzień [week] znów taki jak poprzedni.
  WeeklyDraft withoutWeek(int week) =>
      week == 1 ? this : WeeklyDraft._({..._versions}..remove(week));

  List<ProtocolPart> read(int week) => [
    for (final part in inWeek(week)) part.read(),
  ];

  /// Zmiany względem poprzednich tygodni. Wersja, która niczego nie zmienia,
  /// nie jest zmianą.
  List<WeekChange> readChanges() {
    final changes = <WeekChange>[];
    var previous = read(1);
    for (final week in starts.skip(1)) {
      final parts = read(week);
      if (formatParts(parts) != formatParts(previous)) {
        changes.add(WeekChange(fromWeek: week, intervals: parts));
      }
      previous = parts;
    }
    return changes;
  }

  /// Pierwszy tydzień, w którym czegoś brakuje; `null`, gdy wszystkie są
  /// w porządku.
  int? get firstInvalidWeek {
    for (final week in starts) {
      try {
        EnduranceProtocol(main: read(week));
      } on ValidationException {
        return week;
      }
    }
    return null;
  }

  @override
  String toString() => '$_versions';
}

/// Cały protokół w trakcie wpisywania.
class ProtocolDraft {
  ProtocolDraft({
    List<SegmentDraft> warmUp = const [],
    WeeklyDraft? main,
    List<SegmentDraft> coolDown = const [],
  }) : warmUp = List.unmodifiable(warmUp),
       main = main ?? WeeklyDraft(const []),
       coolDown = List.unmodifiable(coolDown);

  factory ProtocolDraft.of(
    EnduranceProtocol protocol, {
    Iterable<WeekChange> changes = const [],
    BlockWeeks? weeks,
  }) => ProtocolDraft(
    warmUp: segmentsOf(protocol.warmUp),
    main: WeeklyDraft.of(protocol.main, changes, weeks: weeks?.count ?? 1),
    coolDown: segmentsOf(protocol.coolDown),
  );

  /// Odcinki jeden pod drugim. Powtórzenia i przerwy z rozgrzewki stają się
  /// zwykłymi wierszami, a trening zostaje ten sam.
  static List<SegmentDraft> segmentsOf(List<ProtocolPart> parts) => [
    for (final part in parts)
      for (final ProtocolStep(:length, :intensity) in part.steps(
        StepRole.warmUp,
      ))
        SegmentDraft(length: LengthCell.of(length), intensity: intensity),
  ];

  final List<SegmentDraft> warmUp;
  final WeeklyDraft main;
  final List<SegmentDraft> coolDown;

  ProtocolDraft copyWith({
    List<SegmentDraft>? warmUp,
    WeeklyDraft? main,
    List<SegmentDraft>? coolDown,
  }) => ProtocolDraft(
    warmUp: warmUp ?? this.warmUp,
    main: main ?? this.main,
    coolDown: coolDown ?? this.coolDown,
  );

  /// Protokół w tygodniu [week]; [ValidationException], gdy w komórkach
  /// czegoś brakuje.
  EnduranceProtocol read({int week = 1}) => EnduranceProtocol(
    warmUp: _partsOf(warmUp),
    main: main.read(week),
    coolDown: _partsOf(coolDown),
  );

  static List<ProtocolPart> _partsOf(List<SegmentDraft> segments) => [
    for (final segment in segments)
      switch (segment.read()) {
        (:final length, :final intensity) => IntervalPart(
          lengths: [length],
          intensity: intensity,
        ),
      },
  ];

  @override
  String toString() => '$warmUp | $main | $coolDown';
}
