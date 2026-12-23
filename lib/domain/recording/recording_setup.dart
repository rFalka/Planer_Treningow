import '../endurance_protocol.dart';
import '../time_range.dart';
import 'channel.dart';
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

/// Wczytany plik razem z podziałem na odcinki. Zmiana daje nowy obiekt.
class RecordingSetup {
  RecordingSetup(Recording recording) : this._(recording);

  RecordingSetup._(
    this.recording, {
    this.method = SplitMethod.found,
    this.searched,
    this.protocol,
    this.shift = Duration.zero,
    this._custom,
  });

  final Recording recording;

  final SplitMethod method;

  /// Kanał, w którym szuka się interwałów; `null`, gdy we wszystkich naraz.
  final Channel? searched;

  /// Ostatnio wpisany protokół.
  final EnduranceProtocol? protocol;

  /// O ile ręcznie przesunięto dopasowany protokół.
  final Duration shift;

  /// Odcinki poprawione ręcznie.
  final WorkoutSplit? _custom;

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

  /// Szuka interwałów od nowa, w kanale [by] albo we wszystkich naraz.
  RecordingSetup searching({Channel? by}) =>
      _copy(method: SplitMethod.found, searched: () => by, custom: () => null);

  RecordingSetup withoutSplit() =>
      _copy(method: SplitMethod.whole, custom: () => null);

  /// Dopasowuje [protocol] do zapisu. Rzuca wyjątek, gdy nie da się go
  /// zmieścić.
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

  RecordingSetup _customized(WorkoutSplit split) =>
      _copy(method: SplitMethod.custom, custom: () => split);

  RecordingSetup _copy({
    SplitMethod? method,
    Channel? Function()? searched,
    EnduranceProtocol? protocol,
    Duration? shift,
    WorkoutSplit? Function()? custom,
  }) => RecordingSetup._(
    recording,
    method: method ?? this.method,
    searched: searched == null ? this.searched : searched(),
    protocol: protocol ?? this.protocol,
    shift: shift ?? this.shift,
    custom: custom == null ? _custom : custom(),
  );
}
