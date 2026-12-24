import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/doubled_steps.dart';
import 'package:planer_treningow/domain/recording/recording.dart';

final _start = DateTime.utc(2026, 12, 21, 17);

List<RecordSample> _samples(double Function(int second) steps) => [
  for (var second = 0; second < 300; second++)
    (
      time: _start.add(Duration(seconds: second)),
      values: {Channel.cadence: steps(second)},
    ),
];

/// Schody: kolejne fragmenty jako sekundy, kroki na minutę i tętno.
Recording _stairs(
  List<(int seconds, double steps, double beats)> parts, {
  HeartRateZones? zones,
}) => Recording(
  activity: Activity.stairs,
  start: _start,
  zones: zones,
  channels: {
    Channel.cadence: [
      for (final (seconds, steps, _) in parts)
        for (var second = 0; second < seconds; second++) steps,
    ],
    Channel.heartRate: [
      for (final (seconds, _, beats) in parts)
        for (var second = 0; second < seconds; second++) beats,
    ],
  },
);

double _stepsAt(Recording recording, int second) =>
    recording.valueAt(Channel.cadence, Duration(seconds: second))!;

void main() {
  group('odczyty przeskakujące między tempem i dwa razy szybszym', () {
    test('biorą się z tego niższego', () {
      final corrected = withoutDoubledSteps(
        _samples((second) => second ~/ 7 % 3 == 0 ? 160 : 80),
      )!;
      expect(
        {for (final sample in corrected) sample.values[Channel.cadence]},
        {80.0},
      );
    });

    test('równe tempo zostaje', () {
      expect(withoutDoubledSteps(_samples((_) => 160)), isNull);
    });

    test('pojedyncze niskie odczyty to pomyłka, a nie prawdziwe tempo', () {
      expect(
        withoutDoubledSteps(_samples((second) => second % 20 == 0 ? 55 : 110)),
        isNull,
      );
    });

    test('interwały dwa razy szybsze od przerw zostają', () {
      // Zmiana tempa z 55 na 110 to nie zdwojenie, jeśli trwa. Dotyczy to
      // także pierwszych i ostatnich sekund interwału.
      for (final seconds in const [150, 60, 30]) {
        expect(
          withoutDoubledSteps(
            _samples((second) => second ~/ seconds % 2 == 0 ? 55 : 110),
          ),
          isNull,
          reason: 'co $seconds s',
        );
      }
    });
  });

  group('kroki zdwojone w całym lekkim treningu', () {
    final zones = HeartRateZones.fromMax(200);

    test('zdradza niskie tętno', () {
      final recording = withoutDoubledEasySteps(
        _stairs(const [(1800, 108, 135)], zones: zones),
      );
      expect(recording.average(Channel.cadence), 54);
      expect(recording.uncorrected!.average(Channel.cadence), 108);
    });

    test('przy wysokim tętnie to naprawdę szybkie schody', () {
      final hard = _stairs(const [(1800, 108, 182)], zones: zones);
      expect(withoutDoubledEasySteps(hard), same(hard));
    });

    test('sprawny człowiek robi 88 kroków przy średnim tętnie', () {
      // Wystarcza do tego VO2max 57, a zdwojenie wymagałoby 60.
      final fit = _stairs(const [(1800, 88, 152)], zones: zones);
      expect(withoutDoubledEasySteps(fit), same(fit));
      // Przy 100 krokach i tym samym tętnie byłoby to już 64.
      final doubled = _stairs(const [(1800, 100, 152)], zones: zones);
      expect(withoutDoubledEasySteps(doubled).average(Channel.cadence), 50);
    });

    test('wolnych schodów to nie dotyczy', () {
      final slow = _stairs(const [(1800, 55, 120)], zones: zones);
      expect(withoutDoubledEasySteps(slow), same(slow));
    });
  });

  test('w rozgrzewce kroki dzielą się na pół, a w interwałach nie', () {
    final recording = withoutDoubledEasySteps(
      _stairs(const [
        (360, 110, 140),
        (240, 104, 192),
        (400, 0, 150),
        (240, 104, 196),
      ], zones: HeartRateZones.fromMax(210)),
    );
    expect(_stepsAt(recording, 200), 55);
    expect(_stepsAt(recording, 500), 104);
    // Koniec interwału bywa zaliczony do przerwy, w której tętno spada.
    expect(_stepsAt(recording, 597), 104);
    expect(_stepsAt(recording, 1100), 104);
  });

  test('bez tętna maksymalnego decyduje najcięższy odcinek', () {
    final recording = withoutDoubledEasySteps(
      _stairs(const [(360, 110, 140), (240, 104, 192)]),
    );
    expect(_stepsAt(recording, 200), 55);
    expect(_stepsAt(recording, 500), 104);
  });

  test('wolniejsze kroki przy niższym tętnie są prawdziwe', () {
    final stairs = _stairs(const [(360, 88, 140), (240, 120, 192)]);
    expect(withoutDoubledEasySteps(stairs), same(stairs));
  });

  test('bez tętna nic się nie zmienia', () {
    final recording = Recording(
      activity: Activity.stairs,
      start: _start,
      channels: {Channel.cadence: List.filled(600, 110)},
    );
    expect(withoutDoubledEasySteps(recording), same(recording));
  });
}
