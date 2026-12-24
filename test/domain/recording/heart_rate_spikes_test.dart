import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/heart_rate_spikes.dart';
import 'package:planer_treningow/domain/recording/recording.dart';

import '../../recordings.dart';

Recording _beats(List<double> beats) => Recording(
  activity: Activity.running,
  start: DateTime.utc(2026, 12, 21, 17),
  channels: {Channel.heartRate: beats},
);

/// Tętno 150 z fragmentami o innej wartości.
List<double> _steadyWith(Map<(int, int), double> parts) => [
  for (var second = 0; second < 300; second++)
    parts.entries
            .where((part) => second >= part.key.$1 && second < part.key.$2)
            .firstOrNull
            ?.value ??
        150,
];

void main() {
  test('skok w górę i w dół zastępuje prosta', () {
    final recording = _beats(_steadyWith({(100, 106): 205, (200, 208): 90}));
    final spikes = HeartRateSpikes.of(recording)!;
    expect(spikes.count, 2);
    expect(spikes.time, const Duration(seconds: 14));
    expect(spikes.removed.valuesOf(Channel.heartRate).toSet(), {150.0});
    expect(
      recording.rangeOf(Channel.heartRate, recording.whole)!.highest,
      205,
      reason: 'oryginał się nie zmienia',
    );
  });

  test('prosta łączy różne poziomy', () {
    final beats = [
      for (var second = 0; second < 300; second++) second < 150 ? 140.0 : 150.0,
    ];
    for (var second = 146; second < 154; second++) {
      beats[second] = 210;
    }
    final removed = HeartRateSpikes.of(_beats(beats))!.removed
        .valuesOf(Channel.heartRate);
    final filled = removed.sublist(146, 154);
    expect(filled.every((value) => value > 140 && value < 150), isTrue);
    expect([...filled]..sort(), filled, reason: 'bez cofania');
    expect(filled.every((value) => value == value.roundToDouble()), isTrue);
  });

  test('zwykłe interwały i opadanie po wysiłku to nie skoki', () {
    final run = recordingOf([
      (300, 0.4),
      ...intervalsOf(6, 60, rest: 60, load: 1, easy: 0.2),
      (300, 0),
    ]);
    expect(HeartRateSpikes.of(run), isNull);
  });

  test('szybki, ale płynny spadek i powrót zostaje', () {
    // Zjazd: w 20 s ze 160 na 115 i z powrotem. Różnica od otoczenia jest
    // duża, ale w żadnych 2 s tętno nie skacze.
    final descent = _beats([
      for (var second = 0; second < 300; second++)
        160 - 45 * (1 - ((second - 150).abs() / 20).clamp(0, 1)),
    ]);
    expect(HeartRateSpikes.of(descent), isNull);
  });

  test('po pauzie tętno może być inne', () {
    final beats = _steadyWith({(120, 150): double.nan, (150, 300): 105});
    expect(HeartRateSpikes.of(_beats(beats)), isNull);
    // Także krótki fragment między dwiema pauzami.
    final between = _steadyWith({
      (120, 121): double.nan,
      (121, 131): 105,
      (131, 132): double.nan,
    });
    expect(HeartRateSpikes.of(_beats(between)), isNull);
  });

  test('bez tętna nie ma czego szukać', () {
    expect(
      HeartRateSpikes.of(
        recordingOf(const [(300, 0.5)], channels: const {Channel.speed}),
      ),
      isNull,
    );
  });
}
