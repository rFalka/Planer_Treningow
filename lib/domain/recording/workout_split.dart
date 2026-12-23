import '../endurance_equipment.dart';
import '../endurance_progress.dart';
import '../endurance_protocol.dart';
import '../endurance_result.dart';
import '../exercise.dart';
import '../time_range.dart';
import 'recording.dart';

/// Podział zapisu na odcinki wysiłku i przerwy między nimi.
///
/// Bez odcinków cały zapis jest jednym ciągłym wysiłkiem.
class WorkoutSplit {
  WorkoutSplit(Iterable<TimeRange> work, {this.protocol})
    : work = List.unmodifiable(
        <TimeRange>[...work]..sort((a, b) => a.from.compareTo(b.from)),
      );

  /// Odcinki wysiłku po kolei; nie nachodzą na siebie.
  final List<TimeRange> work;

  /// Wpisany protokół, z którego są odcinki; `null`, gdy znalazł je program
  /// albo ktoś poprawił je ręcznie.
  final EnduranceProtocol? protocol;

  /// Czy odcinki się powtarzają, a nie jest to jeden ciągły wysiłek.
  bool get hasIntervals => work.length > 1;

  /// Przerwa po odcinku [index]; `null` po ostatnim.
  TimeRange? restAfter(int index) => index + 1 < work.length
      ? (from: work[index].to, to: work[index + 1].from)
      : null;

  /// Odcinki w zapisie skróconym do [part], liczone od jego początku.
  WorkoutSplit cut(TimeRange part) => WorkoutSplit([
    for (final range in work)
      if (range.to > part.from && range.from < part.to)
        (
          from: range.from < part.from ? Duration.zero : range.from - part.from,
          to: (range.to > part.to ? part.to : range.to) - part.from,
        ),
  ]);

  /// Podział bez odcinka [index].
  WorkoutSplit without(int index) => WorkoutSplit([...work]..removeAt(index));

  /// Podział z dodatkowym odcinkiem. Odcinki, na które nachodzi, skraca albo
  /// zastępuje.
  WorkoutSplit adding(TimeRange added) => WorkoutSplit([
    for (final range in work) ...[
      if (range.from < added.from)
        (from: range.from, to: range.to < added.from ? range.to : added.from),
      if (range.to > added.to)
        (from: range.from > added.to ? range.from : added.to, to: range.to),
    ],
    added,
  ]);

  /// Podział przesunięty w czasie, bez wychodzenia poza zapis długości
  /// [length].
  WorkoutSplit shifted(Duration shift, {required Duration length}) {
    Duration moved(Duration moment) {
      final time = moment + shift;
      return time.isNegative
          ? Duration.zero
          : time > length
          ? length
          : time;
    }

    return WorkoutSplit([
      for (final (:from, :to) in work)
        if (moved(to) > moved(from)) (from: moved(from), to: moved(to)),
    ], protocol: protocol);
  }

  /// Zapis w takiej postaci, jaką daje protokół wykonany z aplikacją. Dzięki
  /// temu tętno z obu liczy ta sama analiza.
  EnduranceEntry entryFrom(Recording recording) {
    final protocol = _protocolFor(recording);
    final ranges = _rangesFor(recording);
    return EnduranceEntry(
      date: recording.start,
      exercise: EnduranceExercise(
        name: recording.activity.label,
        equipment: EnduranceEquipment.other,
        protocol: protocol,
      ),
      result: EnduranceResult(
        startedAt: recording.start,
        laps: [
          for (final (index, range) in ranges.indexed)
            if (range.length >= const Duration(seconds: 1))
              (step: index, start: range.from, duration: range.length),
        ],
      ),
      heartRate: recording.heartRate,
    );
  }

  /// Wszystkie odcinki z rozgrzewką i rozchodzeniem, po kolei.
  List<TimeRange> _rangesFor(Recording recording) {
    if (work.isEmpty) return [recording.whole];
    final edges = [
      if (_hasWarmUp) Duration.zero,
      for (final (:from, :to) in work) ...[from, to],
      if (_hasCoolDown(recording)) recording.length,
    ];
    return [
      for (var index = 1; index < edges.length; index++)
        (from: edges[index - 1], to: edges[index]),
    ];
  }

  bool get _hasWarmUp => work.first.from >= const Duration(seconds: 1);

  bool _hasCoolDown(Recording recording) =>
      recording.length - work.last.to >= const Duration(seconds: 1);

  /// Protokół z tych samych odcinków co [_rangesFor].
  EnduranceProtocol _protocolFor(Recording recording) {
    if (work.isEmpty) {
      return EnduranceProtocol(main: [_single(recording.length)]);
    }
    final rests = [
      for (var index = 0; index + 1 < work.length; index++)
        restAfter(index)!.length,
    ];
    return EnduranceProtocol(
      warmUp: [if (_hasWarmUp) _single(work.first.from)],
      main: [
        ProtocolPart(
          lengths: _nominalLengths,
          recovery: rests.isEmpty
              ? null
              : (length: _lengthOf(_medianOf(rests)), intensity: null),
        ),
      ],
      coolDown: [
        if (_hasCoolDown(recording)) _single(recording.length - work.last.to),
      ],
    );
  }

  static ProtocolPart _single(Duration time) =>
      ProtocolPart(lengths: [_lengthOf(time)]);

  static SegmentLength _lengthOf(Duration time) => SegmentLength.time(
    time < const Duration(seconds: 1) ? const Duration(seconds: 1) : time,
  );

  static Duration _medianOf(List<Duration> times) =>
      ([...times]..sort())[times.length ~/ 2];

  /// Długości odcinków takie, jakie pewnie były w planie: zaokrąglone, a gdy
  /// niewiele się różnią, wszystkie jednakowe.
  List<SegmentLength> get _nominalLengths {
    final times = [for (final range in work) range.length];
    final usual = _medianOf(times);
    final areEqual = times.every(
      (time) => (time - usual).abs() * 100 <= usual * 15,
    );
    return [
      for (final time in times) _lengthOf(_rounded(areEqual ? usual : time)),
    ];
  }

  /// Do 5 s, a powyżej 2 min do 10 s.
  static Duration _rounded(Duration time) {
    final step = time > const Duration(minutes: 2) ? 10 : 5;
    final seconds = (time.inSeconds / step).round() * step;
    return Duration(seconds: seconds == 0 ? time.inSeconds : seconds);
  }
}
