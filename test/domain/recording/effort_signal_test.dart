import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/effort_signal.dart';
import 'package:planer_treningow/domain/recording/recording.dart';

import '../../recordings.dart';

void main() {
  test('mocny odcinek jest blisko 1, a przerwa blisko 0', () {
    final run = recordingOf([
      (300, 0.2),
      ...intervalsOf(4, 240, rest: 180, load: 1, easy: 0.2),
      (300, 0.2),
    ]);
    for (final signal in EffortSignal.combined(run)) {
      expect(signal.hasOutput, isTrue);
      expect(signal.values[300 + 200], greaterThan(0.85));
      expect(signal.values[300 + 240 + 150], lessThan(0.25));
    }
  });

  test('w pauzie zegarka liczy się samo tętno', () {
    // Zegarek stoi od 1100. do 1200. sekundy, a wysiłek trwa.
    final whole = recordingOf(const [(600, 0.2), (1200, 1), (300, 0.2)]);
    final paused = whole.withChannel(Channel.speed, [
      for (final (second, value) in whole.valuesOf(Channel.speed).indexed)
        second >= 1100 && second < 1200 ? Recording.missing : value,
    ]);
    for (final signal in EffortSignal.combined(paused)) {
      expect(signal.values[1150], greaterThan(0.85));
    }
  });

  test('wahania równego treningu zostają małe', () {
    final steady = recordingOf(
      const [(1800, 0.6)],
      channels: const {Channel.speed},
    );
    final values = EffortSignal.combined(steady).single.values;
    final range = values.reduce(math.max) - values.reduce(math.min);
    expect(range, lessThan(0.5));
  });

  test('praca to moc, prędkość albo kroki, a na basenie jej nie ma', () {
    Channel? outputIn(Activity activity, Set<Channel> channels) =>
        EffortSignal.outputOf(
          recordingOf(
            const [(60, 0.5)],
            activity: activity,
            channels: channels,
          ),
        );
    const all = {
      Channel.heartRate,
      Channel.speed,
      Channel.power,
      Channel.cadence,
    };
    expect(outputIn(Activity.cycling, all), Channel.power);
    expect(
      outputIn(Activity.running, const {Channel.speed, Channel.cadence}),
      Channel.speed,
    );
    expect(
      outputIn(Activity.stairs, const {Channel.heartRate, Channel.cadence}),
      Channel.cadence,
    );
    // Kadencja na rowerze nic nie mówi bez oporu.
    expect(outputIn(Activity.cycling, const {Channel.cadence}), isNull);
    expect(outputIn(Activity.swimming, all), isNull);
  });
}
