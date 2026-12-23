import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/recording/smoothing.dart';
import 'package:planer_treningow/domain/recording/steady_segments.dart';

/// Ten sam podział bez pomijania początków: wolniejszy, ale prosty.
List<int> _exactEnds(List<double> seconds, {required int shortest}) {
  const step = 2;
  final values = [
    for (var index = 0; index + step <= seconds.length; index += step)
      (seconds[index] + seconds[index + 1]) / step,
  ];
  final count = values.length;
  final least = shortest ~/ step;
  const penalty = 1 / step;
  final costs = List.filled(count + 1, double.infinity)..[0] = -penalty;
  final starts = List.filled(count + 1, 0);
  for (var end = least; end <= count; end++) {
    for (var start = 0; start <= end - least; start++) {
      final part = values.sublist(start, end);
      final mean = part.reduce((a, b) => a + b) / part.length;
      final spread = part.fold(
        0.0,
        (sum, value) => sum + (value - mean) * (value - mean),
      );
      final cost = costs[start] + spread + penalty;
      if (cost >= costs[end] - 1e-9) continue;
      costs[end] = cost;
      starts[end] = start;
    }
  }
  return [
    for (var end = count; end > 0; end = starts[end])
      end == count ? seconds.length : end * step,
  ].reversed.toList();
}

void main() {
  test('dzieli sygnał w miejscach, w których zmienia się poziom', () {
    final segments = steadySegments(
      RunningSums([
        ...List.filled(120, 0.2),
        ...List.filled(60, 0.9),
        ...List.filled(200, 0.4),
      ]),
      shortest: 10,
    );
    expect(
      [for (final (:from, :to, level: _) in segments) (from, to)],
      [(0, 120), (120, 180), (180, 380)],
    );
    expect(segments[1].level, closeTo(0.9, 0.001));
  });

  test('pomijanie początków nie zmienia wyniku', () {
    final random = math.Random(3);
    for (var round = 0; round < 40; round++) {
      var level = random.nextDouble();
      final signal = [
        for (var second = 0; second < 160 + random.nextInt(80); second++)
          () {
            if (random.nextInt(25) == 0) level = random.nextDouble();
            return (level + (random.nextDouble() - 0.5) * 0.3).clamp(0.0, 1.0);
          }(),
      ];
      for (final shortest in [10, 30]) {
        expect(
          [
            for (final segment in steadySegments(
              RunningSums(signal),
              shortest: shortest,
            ))
              segment.to,
          ],
          _exactEnds(signal, shortest: shortest),
          reason: 'próba $round, od $shortest s',
        );
      }
    }
  });

  test('początek nie odpada, dopóki następny odcinek jest za krótki', () {
    final segments = steadySegments(
      RunningSums([
        ...List.filled(30, 0.0),
        ...List.filled(48, 0.4),
        ...List.filled(36, 0.0),
        ...List.filled(16, 0.8),
      ]),
      shortest: 30,
    );
    expect([for (final segment in segments) segment.to], [30, 130]);
  });

  test('krótki zapis zostaje w jednym kawałku', () {
    final segments = steadySegments(
      RunningSums(const [0.1, 0.9, 0.1, 0.9]),
      shortest: 10,
    );
    expect(segments.single.to, 4);
  });
}
