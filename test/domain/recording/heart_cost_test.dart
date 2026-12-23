import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/heart_cost.dart';
import 'package:planer_treningow/domain/recording/recording.dart';
import 'package:planer_treningow/domain/recording/recording_analysis.dart';
import 'package:planer_treningow/domain/recording/workout_split.dart';

import '../../recordings.dart';

/// Koszt w treningu na schodach: kolejne minuty z tętnem i krokami.
HeartCost? _costOf(
  int minutes, {
  required double Function(int minute) beats,
  double Function(int minute)? steps,
  WorkoutSplit? split,
  Activity activity = Activity.stairs,
}) {
  List<double> each(double Function(int minute) value) => [
    for (var second = 0; second < minutes * 60; second++) value(second ~/ 60),
  ];
  return RecordingAnalysis(
    recording: Recording(
      activity: activity,
      start: DateTime.utc(2026, 12, 21, 17),
      channels: {
        Channel.heartRate: each(beats),
        Channel.cadence: each(steps ?? (_) => 90),
      },
    ),
    split: split ?? WorkoutSplit(const []),
  ).efficiency?.cost;
}

void main() {
  test('równe tętno przy równej pracy to stały koszt', () {
    final cost = _costOf(90, beats: (_) => 140)!;
    expect(cost.risesFrom, isNull);
    expect((cost.last, cost.highest), (1, 1));
    // Pierwszy punkt leży w środku minut 10–20.
    expect(cost.points.first.moment, const Duration(minutes: 15));
  });

  test('mówi, od kiedy ta sama praca kosztuje o 5% więcej', () {
    // Od 40. minuty co minutę o jedno uderzenie więcej, do 160.
    final cost = _costOf(
      90,
      beats: (minute) =>
          minute < 40 ? 140 : (140.0 + minute - 40).clamp(0, 160),
    )!;
    // 5% ze 140 to 7, a punkt to średnia z 10 minut.
    expect(cost.risesFrom!.inMinutes, closeTo(48, 1));
    expect(cost.last, closeTo(160 / 140, 0.001));
  });

  test('chwilowy wzrost, po którym koszt wraca, się nie liczy', () {
    final cost = _costOf(
      90,
      beats: (minute) => minute >= 30 && minute < 45 ? 155 : 140,
    )!;
    expect(cost.risesFrom, isNull);
    expect(cost.highest, greaterThan(1.05));
  });

  test('wolniejsze tempo przy tym samym tętnie też podnosi koszt', () {
    final cost = _costOf(
      90,
      beats: (_) => 140,
      steps: (minute) => minute < 50 ? 90 : 82,
    )!;
    expect(cost.last, closeTo(90 / 82, 0.001));
    expect(cost.risesFrom!.inMinutes, closeTo(52, 3));
  });

  test('przy zupełnie innej pracy nie ma czego porównywać', () {
    final cost = _costOf(
      90,
      beats: (_) => 140,
      steps: (minute) => minute < 60 ? 90 : 60,
    )!;
    expect(cost.points.last.cost, isNull);
    expect(cost.points.first.cost, 1);
    // Gdy większość treningu jest inna, nie ma całej karty.
    expect(
      _costOf(90, beats: (_) => 140, steps: (minute) => minute < 25 ? 90 : 60),
      isNull,
    );
  });

  test('nie ma go w krótkim treningu, interwałach ani w górach', () {
    expect(_costOf(39, beats: (_) => 140), isNull);
    expect(
      _costOf(
        90,
        beats: (_) => 140,
        split: WorkoutSplit([rangeOf(600, 1200), rangeOf(1800, 2400)]),
      ),
      isNull,
    );
    final hike = hikeOf(const [(3600, 300, 1, 140), (3600, -300, 1, 120)]);
    final analysis = RecordingAnalysis(
      recording: hike,
      split: WorkoutSplit(const []),
    );
    expect(analysis.efficiency, isNull);
  });

  test('na rowerze bez pomiaru mocy decyduje teren, więc nie ma kosztu', () {
    final ride = RecordingAnalysis(
      recording: recordingOf(const [(5400, 0.6)], activity: Activity.cycling),
      split: WorkoutSplit(const []),
    );
    expect(ride.efficiency!.cost, isNull);
    expect(ride.efficiency!.change, isNull);
    final measured = RecordingAnalysis(
      recording: recordingOf(
        const [(5400, 0.6)],
        activity: Activity.cycling,
        channels: const {Channel.heartRate, Channel.speed, Channel.power},
      ),
      split: WorkoutSplit(const []),
    );
    expect(measured.efficiency!.cost, isNotNull);
  });
}
