import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/recording.dart';
import 'package:planer_treningow/domain/recording/recording_analysis.dart';
import 'package:planer_treningow/domain/recording/recording_setup.dart';
import 'package:planer_treningow/domain/recording/workout_scheme.dart';
import 'package:planer_treningow/domain/recording/workout_series.dart';
import 'package:planer_treningow/domain/recording/workout_split.dart';

import '../../recordings.dart';

final _zones = HeartRateZones.fromMax(200);

DateTime _day(int day) => DateTime.utc(2026, 6, 1 + day, 16);

/// Interwały 4 × 4 min zrobione [day] dni po 1 czerwca.
RecordingAnalysis _workout(
  int day, {
  double work = 4,
  double beats = 170,
  Channel channel = Channel.speed,
}) => RecordingAnalysis(
  recording: evenIntervals(
    start: _day(day),
    work: work,
    beats: beats,
    channel: channel,
  ),
  split: WorkoutSplit(evenWork()),
  zones: _zones,
);

/// Treningi co tydzień z kolejnym tętnem z [beats].
WorkoutSeries _weekly(List<double> beats, {List<double>? work}) =>
    WorkoutSeries([
      for (final (index, value) in beats.indexed)
        _workout(index * 7, beats: value, work: work?[index] ?? 4),
    ]);

/// Prawdziwy trening norweski: rozgrzewka, 4 × 4 min i rozchodzenie.
Recording _norwegian(
  int day, {
  int count = 4,
  Activity activity = Activity.running,
}) => recordingOf(
  [(360, 0.4), ...intervalsOf(count, 240, rest: 180), (540, 0.3)],
  start: _day(day),
  activity: activity,
);

RecordingAnalysis _analyze(RecordingSetup setup) => RecordingAnalysis(
  recording: setup.recording,
  split: setup.split,
  zones: _zones,
);

void main() {
  test('układa treningi od najstarszego i pomija powtórzone', () {
    final series = WorkoutSeries([
      _workout(14),
      _workout(0),
      _workout(7),
      _workout(14),
    ]);
    expect(
      [for (final workout in series.workouts) workout.recording.start],
      [_day(0), _day(7), _day(14)],
    );
    expect(series.isEnough, isTrue);
  });

  group('tętno przy tej samej pracy', () {
    double beatsIn(WorkoutSeries series, int index) =>
        series.valueOf(SeriesMetric.sameWorkBeats, series.workouts[index])!;

    test('przy równej pracy to po prostu tętno', () {
      final series = _weekly([170, 168, 166]);
      expect(beatsIn(series, 0), closeTo(170, 0.01));
      expect(beatsIn(series, 2), closeTo(166, 0.01));
    });

    test('odlicza różnicę pracy od środkowej', () {
      final series = _weekly([170, 170, 170], work: [3.6, 4, 4.4]);
      // 110 uderzeń powyżej spoczynkowego razy 4 / 3,6 i 4 / 4,4.
      expect(beatsIn(series, 0), closeTo(60 + 110 / 0.9, 0.01));
      expect(beatsIn(series, 1), closeTo(170, 0.01));
      expect(beatsIn(series, 2), closeTo(60 + 110 / 1.1, 0.01));
    });

    test('przy parzystej liczbie treningów środek jest między dwoma', () {
      final series = _weekly([170, 170, 170, 170], work: [3.8, 4, 4.2, 4.4]);
      expect(beatsIn(series, 0), closeTo(60 + 110 * 4.1 / 3.8, 0.01));
    });

    test('nie zgaduje, gdy praca różni się za bardzo', () {
      final series = _weekly([170, 170, 170, 170], work: [3, 4, 4, 4]);
      expect(
        series.valueOf(SeriesMetric.sameWorkBeats, series.workouts.first),
        isNull,
      );
      // Pozostałe trzy wystarczają na kierunek zmian.
      expect(series.metrics, contains(SeriesMetric.sameWorkBeats));
      expect(series.pointsOf(SeriesMetric.sameWorkBeats), hasLength(3));
    });

    test('nie ma go, gdy praca jest z różnych czujników', () {
      final series = WorkoutSeries([
        _workout(0),
        _workout(7),
        _workout(14, channel: Channel.power, work: 250),
      ]);
      expect(series.channel, isNull);
      expect(series.metrics, isNot(contains(SeriesMetric.sameWorkBeats)));
      expect(series.metrics, isNot(contains(SeriesMetric.work)));
      expect(series.metrics, contains(SeriesMetric.effortBeats));
    });
  });

  group('kierunek zmian', () {
    test('jest wyraźny dopiero ponad zwykłe wahania', () {
      final falling = _weekly([180, 176, 172, 168, 164])
          .trendOf(SeriesMetric.sameWorkBeats)!;
      expect(falling.from, closeTo(180, 0.01));
      expect(falling.to, closeTo(164, 0.01));
      expect(falling.change, closeTo(-16, 0.01));
      expect(falling.isClear, isTrue);

      final slight = _weekly([172, 171, 170, 169, 168])
          .trendOf(SeriesMetric.sameWorkBeats)!;
      expect(slight.change, closeTo(-4, 0.01));
      expect(slight.isClear, isFalse);
    });

    test('duży rozrzut zwiększa to, co mogło wyjść przypadkiem', () {
      final even = _weekly([180, 176, 172, 168, 164])
          .trendOf(SeriesMetric.sameWorkBeats)!;
      final uneven = _weekly([170, 186, 162, 178, 164])
          .trendOf(SeriesMetric.sameWorkBeats)!;
      expect(uneven.margin, greaterThan(even.margin * 2));
      expect(uneven.usual, greaterThan(even.usual));
      expect(uneven.isClear, isFalse);
    });

    test('liczy się od pierwszego do ostatniego treningu z tą liczbą', () {
      // Ostatni bez tętna: prosta nie może wyjść poza zmierzone.
      final silent = RecordingAnalysis(
        recording: Recording(
          activity: Activity.running,
          start: _day(300),
          channels: {Channel.speed: List.filled(1680, 4)},
        ),
        split: WorkoutSplit(evenWork()),
        zones: _zones,
      );
      final series = WorkoutSeries([
        for (final (index, beats) in const [180.0, 176.0, 172.0].indexed)
          _workout(index * 7, beats: beats),
        silent,
      ]);
      expect(series.trendOf(SeriesMetric.effortBeats)!.to, closeTo(172, 0.01));
    });

    test('z dwóch treningów go nie ma', () {
      final series = _weekly([180, 160]);
      expect(series.isEnough, isFalse);
      expect(series.trendOf(SeriesMetric.effortBeats), isNull);
      // Same liczby zostają.
      expect(series.metrics, contains(SeriesMetric.effortBeats));
    });

    test('odstępy między treningami mają znaczenie', () {
      // Tętno spada równo w czasie, a treningi są nierówno rozłożone.
      final series = WorkoutSeries([
        _workout(0, beats: 180),
        _workout(2, beats: 179),
        _workout(20, beats: 170),
      ]);
      final trend = series.trendOf(SeriesMetric.effortBeats)!;
      expect(trend.levelAt(series.workouts[1]), closeTo(179, 0.01));
      expect(trend.change, closeTo(-10, 0.01));
    });
  });

  test('spadek po innym czasie nie miesza się z resztą', () {
    RecordingAnalysis workout(int day, {required int rest}) =>
        RecordingAnalysis(
          recording: recordingOf(
            intervalsOf(4, 240, rest: rest),
            start: _day(day),
          ),
          split: WorkoutSplit([
            for (var index = 0; index < 4; index++)
              rangeOf(index * (240 + rest), index * (240 + rest) + 240),
          ]),
          zones: _zones,
        );
    final series = WorkoutSeries([
      workout(0, rest: 180),
      workout(7, rest: 180),
      workout(14, rest: 180),
      // Przerwy krótsze niż minuta, więc spadek jest po 30 s.
      workout(21, rest: 45),
    ]);
    expect(series.workouts.last.heartRate!.averageDrop, isNotNull);
    expect(series.valueOf(SeriesMetric.drop, series.workouts.last), isNull);
    expect(series.pointsOf(SeriesMetric.drop), hasLength(3));
  });

  test('czas od 90% liczy się w minutach i tylko w interwałach', () {
    final series = _weekly([185, 185, 170]);
    final [first, _, last] = series.workouts;
    expect(series.valueOf(SeriesMetric.nearMax, first), closeTo(16, 0.01));
    expect(series.valueOf(SeriesMetric.nearMax, last), 0);
  });

  group('blisko tętna maksymalnego', () {
    test('sam mocniejszy wysiłek obniża przeliczone tętno', () {
      final series = _weekly(
        [192, 193, 194, 195, 196],
        work: [3.8, 3.9, 4, 4.1, 4.2],
      );
      expect(series.isNearLimit, isTrue);
    });

    test('przy pracy, która nie rosła, albo niższym tętnie to nie '
        'przeszkadza', () {
      for (final work in const [
        [4.0, 4.0, 4.0, 4.0, 4.0],
        [4.0, 4.005, 4.01, 4.015, 4.02],
        [4.2, 4.1, 4.0, 3.9, 3.8],
      ]) {
        expect(
          _weekly([196, 195, 194, 193, 192], work: work).isNearLimit,
          isFalse,
          reason: '$work',
        );
      }
      expect(
        _weekly(
          [160, 161, 162, 163, 164],
          work: [3.8, 3.9, 4, 4.1, 4.2],
        ).isNearLimit,
        isFalse,
      );
    });
  });

  group('do otwartego treningu dobiera', () {
    final base = RecordingSetup(_norwegian(0))
        .placing(WorkoutScheme.common.first.protocol);

    Future<WorkoutSeries> series(RecordingSetup base, List<Recording> others) =>
        WorkoutSeries.like(base, others, analyze: _analyze);

    test('treningi, do których pasuje ten sam schemat', () async {
      final result = await series(base, [_norwegian(7), _norwegian(14)]);
      expect(result.workouts, hasLength(3));
      expect(result.omitted, isEmpty);
      for (final workout in result.workouts) {
        expect(workout.split.work, hasLength(4));
        expect(workout.split.protocol, base.protocol);
      }
    });

    test('a resztę odkłada z powodem', () async {
      final steady = recordingOf([(2400, 0.6)], start: _day(20));
      final undated = recordingOf([
        (360, 0.4),
        ...intervalsOf(4, 240, rest: 180),
        (540, 0.3),
      ], start: DateTime.utc(1989, 12, 31));
      final walk = evenIntervals(start: _day(25), work: 1.4, beats: 110);
      final result = await series(RecordingSetup(_norwegian(0)), [
        _norwegian(7),
        _norwegian(9, activity: Activity.rowing),
        _norwegian(11, count: 6),
        steady,
        undated,
        walk,
      ]);
      expect(result.workouts, hasLength(2));
      expect(
        {for (final one in result.omitted) one.recording.start: one.reason},
        {
          _day(9): OmissionReason.otherActivity,
          _day(11): OmissionReason.otherIntervals,
          _day(20): OmissionReason.otherIntervals,
          DateTime.utc(1989, 12, 31): OmissionReason.noDate,
          _day(25): OmissionReason.otherWork,
        },
      );
    });

    test('także mocniejszy albo słabszy trening tego samego typu', () async {
      final base = RecordingSetup(
        evenIntervals(start: _day(0), work: 4, beats: 170),
      );
      final result = await series(base, [
        evenIntervals(start: _day(7), work: 4.8, beats: 175),
        evenIntervals(start: _day(14), work: 3.2, beats: 160),
      ]);
      expect(result.workouts, hasLength(3));
    });

    test('nie podszywa pod schemat treningu bez niego', () async {
      final steady = recordingOf([(2400, 0.6)], start: _day(20));
      final result = await series(base, [_norwegian(7), steady]);
      expect(result.workouts, hasLength(2));
      expect(result.omitted.single.reason, OmissionReason.otherIntervals);
    });

    test('czeka przed każdym kolejnym, żeby ekran się odświeżył', () async {
      var pauses = 0;
      await WorkoutSeries.like(
        base,
        [_norwegian(7), _norwegian(14)],
        analyze: _analyze,
        pause: () async => pauses++,
      );
      expect(pauses, 2);
    });
  });
}
