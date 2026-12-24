import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/heart_rate_doubts.dart';
import 'package:planer_treningow/domain/recording/recording.dart';
import 'package:planer_treningow/domain/recording/recording_setup.dart';

/// Bieg z podanymi kanałami.
Recording _run(
  Map<Channel, List<double>> channels, {
  Activity activity = Activity.running,
}) => Recording(
  activity: activity,
  start: DateTime.utc(2026, 12, 21, 17),
  channels: channels,
);

List<double> _flat(int seconds, double value) => List.filled(seconds, value);

void main() {
  test('zwykły pomiar nie budzi wątpliwości', () {
    final recording = _run({
      Channel.heartRate: _flat(1200, 150),
      Channel.wristHeartRate: _flat(1200, 152),
      Channel.cadence: _flat(1200, 172),
    });
    expect(
      HeartRateDoubt.of(recording, zones: HeartRateZones.fromMax(190)),
      isEmpty,
    );
    expect(
      HeartRateDoubt.of(_run({Channel.speed: _flat(60, 3)})),
      isEmpty,
      reason: 'bez tętna nie ma czego sprawdzać',
    );
  });

  group('pas i nadgarstek', () {
    /// Przez [wrong] sekund z [all] pas pokazuje o 22 mniej.
    Recording worn(int wrong, {int all = 1200}) => _run({
      Channel.heartRate: [..._flat(wrong, 98), ..._flat(all - wrong, 120)],
      Channel.wristHeartRate: _flat(all, 120),
    });

    test('różne przez dłuższy czas', () {
      final [SensorsDisagree(:difference, :share)] = HeartRateDoubt.of(
        worn(600),
      ).cast<SensorsDisagree>();
      expect(difference, closeTo(11, 0.5));
      expect(share, closeTo(0.5, 0.02));
    });

    test('chwilowa różnica to jeszcze nic', () {
      expect(HeartRateDoubt.of(worn(40)), isEmpty);
      // Duża część bardzo krótkiego treningu to dalej tylko chwila.
      expect(HeartRateDoubt.of(worn(45, all: 500)), isEmpty);
      // Dwie minuty z dwóch godzin nie zmieniają wyniku.
      expect(HeartRateDoubt.of(worn(120, all: 7200)), isEmpty);
    });

    test('tętno z nadgarstka można wziąć zamiast pasa i cofnąć', () {
      final setup = RecordingSetup(worn(600));
      final wrist = setup.withWrist(isUsed: true);
      expect(wrist.recording.average(Channel.heartRate), 120);
      expect(HeartRateDoubt.of(wrist.recording), isEmpty);
      final back = wrist.withWrist(isUsed: false);
      expect(back.recording.average(Channel.heartRate), closeTo(109, 0.1));
    });

    test('po przycięciu nadal bierze nadgarstek', () {
      final wrist = RecordingSetup(worn(600)).withWrist(isUsed: true).trimmedTo(
        (from: const Duration(minutes: 1), to: const Duration(minutes: 5)),
      );
      expect(wrist.recording.average(Channel.heartRate), 120);
    });
  });

  group('tętno równe krokom', () {
    /// Tętno 140, a od 600. do 900. sekundy [locked].
    Recording run(double locked, {double cadence = 172}) => _run({
      Channel.heartRate: [
        ..._flat(600, 140),
        ..._flat(300, locked),
        ..._flat(300, 142),
      ],
      Channel.cadence: _flat(1200, cadence),
    });

    test('zdradza skok na tempo kroków', () {
      final [StepRhythm(:range, :beats)] = HeartRateDoubt.of(run(171))
          .cast<StepRhythm>();
      expect((range.from.inSeconds, range.to.inSeconds), (600, 900));
      expect(beats, 171);
    });

    test('bez skoku to zwykły szybki bieg', () {
      final fast = _run({
        Channel.heartRate: [
          for (var second = 0; second < 1200; second++)
            second < 300 ? 120 + second * 52 / 300 : 172,
        ],
        Channel.cadence: _flat(1200, 172),
      });
      expect(HeartRateDoubt.of(fast), isEmpty);
    });

    test('inne tętno albo inna dyscyplina nic nie znaczy', () {
      expect(HeartRateDoubt.of(run(160)), isEmpty);
      final ride = _run({
        Channel.heartRate: run(90).valuesOf(Channel.heartRate),
        Channel.cadence: _flat(1200, 90),
      }, activity: Activity.cycling);
      expect(HeartRateDoubt.of(ride), isEmpty);
    });
  });

  test('brak pomiaru nie liczy pauz', () {
    const none = Recording.missing;
    Recording run({required double inGap}) => _run({
      Channel.heartRate: [
        ..._flat(900, 150),
        ..._flat(300, none),
        ..._flat(300, 150),
      ],
      Channel.speed: [..._flat(900, 3), ..._flat(300, inGap), ..._flat(300, 3)],
    });
    final [BeatsMissing(:share)] = HeartRateDoubt.of(run(inGap: 3))
        .cast<BeatsMissing>();
    expect(share, closeTo(0.2, 0.001));
    expect(HeartRateDoubt.of(run(inGap: none)), isEmpty);
  });

  test('tętno ponad ustawionym maksymalnym', () {
    final recording = _run({
      Channel.heartRate: [..._flat(600, 150), ..._flat(20, 193)],
    });
    final [AboveMaximum(:reached, :maximum)] = HeartRateDoubt.of(
      recording,
      zones: HeartRateZones.fromMax(190),
    ).cast<AboveMaximum>();
    expect((reached, maximum), (193, 190));
    expect(
      HeartRateDoubt.of(recording, zones: HeartRateZones.fromMax(193)),
      isEmpty,
    );
    // Pojedynczy odczyt to błąd czujnika, a nie nowe maksimum.
    final spike = _run({
      Channel.heartRate: [..._flat(600, 150), 200, ..._flat(600, 150)],
    });
    expect(
      HeartRateDoubt.of(spike, zones: HeartRateZones.fromMax(190)),
      isEmpty,
    );
  });
}
