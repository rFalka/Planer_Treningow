import '../endurance_equipment.dart';
import '../endurance_progress.dart';
import '../endurance_protocol.dart';
import '../endurance_result.dart';
import '../exercise.dart';
import '../time_range.dart';
import 'protocol_fitting.dart';
import 'recording.dart';

/// Część treningu, np. wszystkie przerwy; rozgrzewka to jeden fragment.
typedef WorkoutPart = ({StepRole role, List<TimeRange> ranges});

/// Podział zapisu na odcinki wysiłku i przerwy między nimi.
///
/// Bez odcinków cały zapis jest jednym ciągłym wysiłkiem.
class WorkoutSplit {
  WorkoutSplit(
    Iterable<TimeRange> work, {
    this.protocol,
    this.warmUp,
    this.coolDown,
  }) : work = List.unmodifiable(
         <TimeRange>[...work]..sort((a, b) => a.from.compareTo(b.from)),
       );

  /// Podział według protokołu położonego na zapisie.
  factory WorkoutSplit.placed(PlacedProtocol placed) {
    TimeRange? joined(StepRole role) {
      final ranges = placed.rangesOf(role);
      return ranges.isEmpty
          ? null
          : (from: ranges.first.from, to: ranges.last.to);
    }

    return WorkoutSplit(
      placed.rangesOf(StepRole.work),
      protocol: placed.protocol,
      warmUp: joined(StepRole.warmUp),
      coolDown: joined(StepRole.coolDown),
    );
  }

  /// Odcinki wysiłku po kolei; nie nachodzą na siebie.
  final List<TimeRange> work;

  /// Wpisany protokół, z którego są odcinki; `null`, gdy znalazł je program
  /// albo ktoś poprawił je ręcznie.
  final EnduranceProtocol? protocol;

  /// Rozgrzewka i rozchodzenie z protokołu; `null`, gdy ich nie podano.
  /// Wtedy jest nimi wszystko przed pierwszym i po ostatnim odcinku.
  final TimeRange? warmUp;
  final TimeRange? coolDown;

  /// Czy odcinki się powtarzają, a nie jest to jeden ciągły wysiłek.
  bool get hasIntervals => work.length > 1;

  /// Łączny czas odcinków wysiłku.
  Duration get workTime =>
      work.fold(Duration.zero, (sum, range) => sum + range.length);

  /// Przerwa po odcinku [index]; `null` po ostatnim.
  TimeRange? restAfter(int index) => index + 1 < work.length
      ? (from: work[index].to, to: work[index + 1].from)
      : null;

  /// Rozgrzewka, wysiłek, przerwy i rozchodzenie w [recording]. Są tylko te,
  /// które w nim były; bez odcinków wysiłku nie ma czego dzielić.
  List<WorkoutPart> partsIn(Recording recording) {
    if (work.isEmpty) return const [];
    final before = warmUp ?? (from: Duration.zero, to: work.first.from);
    final after = coolDown ?? (from: work.last.to, to: recording.length);
    return [
      if (before.length >= _shortestPart)
        (role: StepRole.warmUp, ranges: [before]),
      (role: StepRole.work, ranges: work),
      if (hasIntervals)
        (
          role: StepRole.recovery,
          ranges: [
            for (var index = 0; index + 1 < work.length; index++)
              restAfter(index)!,
          ],
        ),
      if (after.length >= _shortestPart)
        (role: StepRole.coolDown, ranges: [after]),
    ];
  }

  /// Kilka sekund przed pierwszym odcinkiem to jeszcze nie rozgrzewka.
  static const _shortestPart = Duration(seconds: 10);

  /// Odcinki w zapisie skróconym do [part], liczone od jego początku.
  WorkoutSplit cut(TimeRange part) => _moved(
    (moment) =>
        (moment < part.from
            ? part.from
            : moment > part.to
            ? part.to
            : moment) -
        part.from,
  );

  /// Podział bez odcinka [index].
  WorkoutSplit without(int index) => _withWork([...work]..removeAt(index));

  /// Podział z dodatkowym odcinkiem. Odcinki, na które nachodzi, skraca albo
  /// zastępuje.
  WorkoutSplit adding(TimeRange added) => _withWork([
    for (final range in work) ...[
      if (range.from < added.from)
        (from: range.from, to: range.to < added.from ? range.to : added.from),
      if (range.to > added.to)
        (from: range.from > added.to ? range.from : added.to, to: range.to),
    ],
    added,
  ]);

  /// Odcinki poprawione ręcznie; rozgrzewka z protokołu nie może wtedy
  /// nachodzić na wysiłek.
  WorkoutSplit _withWork(List<TimeRange> work) {
    final split = WorkoutSplit(work);
    if (split.work.isEmpty) return split;
    final (first, last) = (split.work.first.from, split.work.last.to);
    return WorkoutSplit(
      work,
      warmUp: switch (warmUp) {
        final range? when range.from < first => (from: range.from, to: first),
        _ => null,
      },
      coolDown: switch (coolDown) {
        final range? when range.to > last => (from: last, to: range.to),
        _ => null,
      },
    );
  }

  /// Podział przesunięty w czasie, bez wychodzenia poza zapis długości
  /// [length].
  WorkoutSplit shifted(Duration shift, {required Duration length}) =>
      _moved(protocol: protocol, (moment) {
        final time = moment + shift;
        return time.isNegative
            ? Duration.zero
            : time > length
            ? length
            : time;
      });

  /// Każda granica w nowym miejscu; odcinki, z których nic nie zostało,
  /// znikają.
  WorkoutSplit _moved(
    Duration Function(Duration moment) place, {
    EnduranceProtocol? protocol,
  }) {
    TimeRange? moved(TimeRange? range) {
      if (range == null) return null;
      final (from, to) = (place(range.from), place(range.to));
      return to > from ? (from: from, to: to) : null;
    }

    return WorkoutSplit(
      work.map(moved).nonNulls,
      protocol: protocol,
      warmUp: moved(warmUp),
      coolDown: moved(coolDown),
    );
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
        IntervalPart(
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
      IntervalPart(lengths: [_lengthOf(time)]);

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
