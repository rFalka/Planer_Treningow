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
    : this._(
        source,
        kept: null,
        keepsSpikes: true,
        keepsDoubledSteps: false,
        usesWrist: false,
      );

  RecordingSetup._(
    this._source, {
    required this._kept,
    required this.keepsSpikes,
    required this.keepsDoubledSteps,
    required this.usesWrist,
    this.method = SplitMethod.found,
    this.searched,
    this.protocol,
    this.followsChart = true,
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

  /// Czy zamiast tętna z pasa wziąć to z nadgarstka.
  final bool usesWrist;

  final SplitMethod method;

  /// Kanał, w którym szuka się interwałów; `null`, gdy we wszystkich naraz.
  final Channel? searched;

  /// Ostatnio wpisany protokół, zwykle razem z rozgrzewką i rozchodzeniem.
  final EnduranceProtocol? protocol;

  /// Czy granice odcinków protokołu dociągać do zmian na wykresie. Bez tego
  /// odcinki trwają co do sekundy tyle, ile w protokole.
  final bool followsChart;

  /// O ile ręcznie przesunięto położony protokół.
  final Duration shift;

  /// Odcinki poprawione ręcznie.
  final WorkoutSplit? _custom;

  /// Zapis po przycięciu i wyborze czujników, jeszcze ze skokami.
  late final Recording _cut = () {
    final whole = keepsDoubledSteps ? _source.uncorrected ?? _source : _source;
    final cut = switch (_kept) {
      final kept? => whole.cut(kept),
      null => whole,
    };
    return usesWrist && cut.has(Channel.wristHeartRate)
        ? cut.withChannel(
            Channel.heartRate,
            cut.valuesOf(Channel.wristHeartRate),
          )
        : cut;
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

  /// Protokół położony na zapisie; `null` przy innym podziale.
  late final PlacedProtocol? placed = switch (protocol) {
    final protocol? when method == SplitMethod.protocol => placeProtocol(
      recording,
      protocol,
      followsChart: followsChart,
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

  WorkoutSplit _fromProtocol() =>
      WorkoutSplit.placed(placed!).shifted(shift, length: recording.length);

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
      next.placed;
      return next;
    } on ValidationException {
      // Z protokołu nie został ani jeden cały odcinek.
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

  RecordingSetup withWrist({required bool isUsed}) => _copy(usesWrist: isUsed);

  /// Szuka interwałów od nowa, w kanale [by] albo we wszystkich naraz.
  RecordingSetup searching({Channel? by}) =>
      _copy(method: SplitMethod.found, searched: () => by, custom: () => null);

  RecordingSetup withoutSplit() =>
      _copy(method: SplitMethod.whole, custom: () => null);

  /// Kładzie [protocol] na zapisie. Rzuca [ValidationException], gdy nie
  /// mieści się w nim ani jeden odcinek wysiłku.
  RecordingSetup placing(EnduranceProtocol protocol, {bool? followsChart}) {
    final next = _copy(
      method: SplitMethod.protocol,
      protocol: protocol,
      followsChart: followsChart,
      shift: Duration.zero,
      custom: () => null,
    );
    // Szuka miejsca od razu, żeby błąd wyszedł tutaj, a nie na ekranie.
    next.placed;
    return next;
  }

  /// Przesuwa położony protokół o [change].
  RecordingSetup shiftedBy(Duration change) => _copy(shift: shift + change);

  RecordingSetup withInterval(TimeRange range) =>
      _customized(split.adding(range));

  RecordingSetup withoutInterval(int index) =>
      _customized(split.without(index));

  /// Inny plik potraktowany tak samo: z tym samym sposobem podziału
  /// i usuwaniem skoków. Protokół, z którego nic się w nim nie mieści,
  /// i odcinki poprawione ręcznie zastępuje wykrywanie.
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
          return next.placing(protocol!, followsChart: followsChart);
        } on ValidationException {
          return next;
        }
    }
  }

  /// Czy trening dzieli się tak samo jak [other]: ma tyle samo podobnie
  /// długich interwałów, a narzucony schemat do niego pasuje.
  bool isSplitLike(RecordingSetup other) {
    if (other.placed case final placed?) {
      final own = this.placed;
      if (own == null || placed.isClear && !own.isClear) return false;
    }
    if (split.hasIntervals != other.split.hasIntervals) return false;
    if (!split.hasIntervals) return true;
    final (own, theirs) = (split.workTime, other.split.workTime);
    return split.work.length == other.split.work.length &&
        (own - theirs).abs() * 4 <= theirs;
  }

  RecordingSetup _customized(WorkoutSplit split) =>
      _copy(method: SplitMethod.custom, custom: () => split);

  RecordingSetup _copy({
    TimeRange? Function()? kept,
    bool? keepsSpikes,
    bool? keepsDoubledSteps,
    bool? usesWrist,
    SplitMethod? method,
    Channel? Function()? searched,
    EnduranceProtocol? protocol,
    bool? followsChart,
    Duration? shift,
    WorkoutSplit? Function()? custom,
  }) => RecordingSetup._(
    _source,
    kept: kept == null ? _kept : kept(),
    keepsSpikes: keepsSpikes ?? this.keepsSpikes,
    keepsDoubledSteps: keepsDoubledSteps ?? this.keepsDoubledSteps,
    usesWrist: usesWrist ?? this.usesWrist,
    method: method ?? this.method,
    searched: searched == null ? this.searched : searched(),
    protocol: protocol ?? this.protocol,
    followsChart: followsChart ?? this.followsChart,
    shift: shift ?? this.shift,
    custom: custom == null ? _custom : custom(),
  );
}
