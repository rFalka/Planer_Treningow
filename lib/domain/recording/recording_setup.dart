import '../endurance_protocol.dart';
import '../errors.dart';
import '../language.dart';
import '../time_range.dart';
import 'channel.dart';
import 'heart_rate_spikes.dart';
import 'interval_finder.dart';
import 'protocol_fitting.dart';
import 'recording.dart';
import 'workout_split.dart';

/// Skąd biorą się odcinki wysiłku.
enum SplitMethod {
  /// Program sam szuka powtarzanego wysiłku.
  found,

  /// Wpisany protokół dopasowany do zapisu.
  protocol,

  /// Cały zapis to jeden wysiłek.
  whole,

  /// Odcinki poprawione ręcznie.
  custom,
}

/// Wczytany plik razem z tym, co z nim zrobiono: poprawkami zapisu
/// i podziałem na odcinki.
///
/// Zmiana daje nowy obiekt, a sam plik zostaje taki, jaki był, więc każdą
/// poprawkę da się cofnąć.
class RecordingSetup {
  RecordingSetup(Recording source)
    : this._(source, kept: null, keepsSpikes: true, keepsDoubledSteps: false);

  RecordingSetup._(
    this._source, {
    required this._kept,
    required this.keepsSpikes,
    required this.keepsDoubledSteps,
    this.method = SplitMethod.found,
    this.searched,
    this.protocol,
    this.shift = Duration.zero,
    this._custom,
  });

  /// Zapis dokładnie taki, jak w pliku.
  final Recording _source;

  /// Część, która została po przycięciu; `null`, gdy cały zapis.
  final TimeRange? _kept;

  /// Czy zostawić nagłe skoki tętna.
  final bool keepsSpikes;

  /// Czy zostawić kroki, które zegarek policzył podwójnie.
  final bool keepsDoubledSteps;

  final SplitMethod method;

  /// Kanał, w którym szuka się interwałów; `null`, gdy we wszystkich naraz.
  final Channel? searched;

  /// Ostatnio wpisany protokół.
  final EnduranceProtocol? protocol;

  /// O ile ręcznie przesunięto dopasowany protokół.
  final Duration shift;

  /// Odcinki poprawione ręcznie.
  final WorkoutSplit? _custom;

  /// Zapis po przycięciu i wyborze wersji kroków, jeszcze ze skokami.
  late final Recording _cut = () {
    final whole = keepsDoubledSteps ? _source.uncorrected ?? _source : _source;
    return switch (_kept) {
      final kept? => whole.cut(kept),
      null => whole,
    };
  }();

  /// Skoki tętna w zapisie; `null`, gdy ich nie ma.
  late final HeartRateSpikes? spikes = HeartRateSpikes.of(_cut);

  /// Zapis po wszystkich poprawkach; to jego dotyczą liczby i wykresy.
  late final Recording recording = switch (spikes) {
    final spikes? when !keepsSpikes => spikes.removed,
    _ => _cut,
  };

  bool get isTrimmed => _kept != null;

  /// Czy zegarek policzył gdzieś kroki podwójnie.
  bool get hasDoubledSteps => _source.uncorrected != null;

  /// Dopasowany protokół; `null` przy innym podziale.
  late final FittedProtocol? fitted = switch (protocol) {
    final protocol? when method == SplitMethod.protocol => fitProtocol(
      recording,
      protocol,
    ),
    _ => null,
  };

  late final WorkoutSplit split = switch (method) {
    SplitMethod.found => _found(),
    SplitMethod.protocol => _fromProtocol(),
    SplitMethod.whole => WorkoutSplit(const []),
    SplitMethod.custom => _custom!,
  };

  WorkoutSplit _found() {
    final intervals = findIntervals(recording, by: searched);
    if (intervals.isNotEmpty) return WorkoutSplit(intervals);
    return WorkoutSplit([if (searched == null) ?findMainEffort(recording)]);
  }

  WorkoutSplit _fromProtocol() {
    final fitted = this.fitted;
    final protocol = this.protocol;
    if (fitted == null || protocol == null) return WorkoutSplit(const []);
    return WorkoutSplit([
      for (final (index, step) in protocol.steps.indexed)
        if (step.role == StepRole.work) fitted.steps[index],
    ], protocol: protocol).shifted(shift, length: recording.length);
  }

  /// Kanały, w których można szukać interwałów osobno.
  List<Channel> get searchable => [
    for (final channel in [
      Channel.power,
      Channel.speed,
      if (recording.activity.isPacedByCadence) Channel.cadence,
      Channel.heartRate,
    ])
      if (recording.has(channel)) channel,
  ];

  /// Zostawia tylko [range], licząc od początku tego, co jest teraz.
  RecordingSetup trimmedTo(TimeRange range) {
    if (range.length < const Duration(seconds: 30)) {
      throw ValidationException(
        tr(
          'Zostaw co najmniej 30 s zapisu.',
          'Keep at least 30 s of the recording.',
        ),
      );
    }
    final start = _kept?.from ?? Duration.zero;
    final next = _copy(
      kept: () => (from: start + range.from, to: start + range.to),
      custom: () => _custom?.cut(range),
    );
    try {
      next.fitted;
      return next;
    } on ValidationException {
      // Protokół nie mieści się w tym, co zostało.
      return next.searching();
    }
  }

  /// Cały zapis z pliku.
  RecordingSetup untrimmed() => _copy(
    kept: () => null,
    custom: () =>
        _custom?.shifted(_kept?.from ?? Duration.zero, length: _source.length),
  );

  RecordingSetup withSpikes({required bool isKept}) =>
      _copy(keepsSpikes: isKept);

  RecordingSetup withDoubledSteps({required bool isKept}) =>
      _copy(keepsDoubledSteps: isKept);

  /// Szuka interwałów od nowa, w kanale [by] albo we wszystkich naraz.
  RecordingSetup searching({Channel? by}) =>
      _copy(method: SplitMethod.found, searched: () => by, custom: () => null);

  RecordingSetup withoutSplit() =>
      _copy(method: SplitMethod.whole, custom: () => null);

  /// Dopasowuje [protocol] do zapisu. Rzuca [ValidationException], gdy nie
  /// da się go zmieścić.
  RecordingSetup fittedTo(EnduranceProtocol protocol) {
    final next = _copy(
      method: SplitMethod.protocol,
      protocol: protocol,
      shift: Duration.zero,
      custom: () => null,
    );
    // Liczy dopasowanie od razu, żeby błąd wyszedł tutaj, a nie na ekranie.
    next.fitted;
    return next;
  }

  /// Przesuwa dopasowany protokół o [change].
  RecordingSetup shiftedBy(Duration change) => _copy(shift: shift + change);

  RecordingSetup withInterval(TimeRange range) =>
      _customized(split.adding(range));

  RecordingSetup withoutInterval(int index) =>
      _customized(split.without(index));

  /// Inny plik potraktowany tak samo: z tym samym sposobem podziału
  /// i usuwaniem skoków. Protokół, który się w nim nie mieści, i odcinki
  /// poprawione ręcznie zastępuje wykrywanie.
  RecordingSetup appliedTo(Recording other) {
    final next = RecordingSetup(other).withSpikes(isKept: keepsSpikes);
    switch (method) {
      case SplitMethod.whole:
        return next.withoutSplit();
      case SplitMethod.found:
        return next.searching(by: searched);
      case SplitMethod.custom:
        return next;
      case SplitMethod.protocol:
        try {
          return next.fittedTo(protocol!);
        } on ValidationException {
          return next;
        }
    }
  }

  RecordingSetup _customized(WorkoutSplit split) =>
      _copy(method: SplitMethod.custom, custom: () => split);

  RecordingSetup _copy({
    TimeRange? Function()? kept,
    bool? keepsSpikes,
    bool? keepsDoubledSteps,
    SplitMethod? method,
    Channel? Function()? searched,
    EnduranceProtocol? protocol,
    Duration? shift,
    WorkoutSplit? Function()? custom,
  }) => RecordingSetup._(
    _source,
    kept: kept == null ? _kept : kept(),
    keepsSpikes: keepsSpikes ?? this.keepsSpikes,
    keepsDoubledSteps: keepsDoubledSteps ?? this.keepsDoubledSteps,
    method: method ?? this.method,
    searched: searched == null ? this.searched : searched(),
    protocol: protocol ?? this.protocol,
    shift: shift ?? this.shift,
    custom: custom == null ? _custom : custom(),
  );
}
