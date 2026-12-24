import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/language.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/recording.dart';

import '../../recordings.dart';

final _start = DateTime.utc(2026, 12, 21, 17);

/// Zapis z pomiarami jednego kanału: sekunda i wartość.
Recording _from(
  Map<int, double> values, {
  Channel channel = Channel.heartRate,
}) => Recording.fromSamples([
  for (final MapEntry(key: second, :value) in values.entries)
    (time: _start.add(Duration(seconds: second)), values: {channel: value}),
]);

void main() {
  group('układanie pomiarów w sekundy', () {
    test('krótką przerwę wypełnia prosta, a długą nic', () {
      final recording = _from({0: 120, 4: 128, 40: 150, 41: 151});
      final beats = recording.valuesOf(Channel.heartRate);
      expect(beats.take(5), [120, 122, 124, 126, 128]);
      expect(beats[5], isNaN);
      expect(beats[39], isNaN);
      expect(recording.seconds, 42);
      expect(recording.pausesIn(), const Duration(seconds: 35));
    });

    test('tętno zostaje liczbą całkowitą, a prędkość nie', () {
      expect(_from({0: 120, 2: 121, 4: 120}).valuesOf(Channel.heartRate), [
        ...[120, 120, 121],
        ...[121, 120],
      ]);
      expect(
        _from({0: 3, 2: 4}, channel: Channel.speed).valuesOf(Channel.speed),
        [3, 3.5, 4],
      );
    });

    test('kolejność pomiarów nie ma znaczenia', () {
      expect(_from({2: 122, 0: 120, 1: 121}).valuesOf(Channel.heartRate), [
        120,
        121,
        122,
      ]);
    });

    test('kroki i moc spadają do zera od razu, a nie stopniowo', () {
      final steps = _from({0: 170, 4: 0, 8: 170}, channel: Channel.cadence);
      expect(steps.valuesOf(Channel.cadence), [
        ...[170, 170, 170, 170],
        ...[0, 0, 0, 0],
        170,
      ]);
    });

    test('z dwóch pomiarów w jednej sekundzie zostaje pierwszy', () {
      final start = DateTime.utc(2026, 12, 21, 17);
      final recording = Recording.fromSamples([
        for (final (milliseconds, beats) in [
          (0, 120.0),
          (1000, 130.0),
          (1600, 170.0),
          (2000, 140.0),
        ])
          (
            time: start.add(Duration(milliseconds: milliseconds)),
            values: {Channel.heartRate: beats},
          ),
      ]);
      expect(recording.valuesOf(Channel.heartRate), [120, 130, 140]);
    });

    test('pomyłki czujnika są pomijane', () {
      final beats = _from({0: 120, 1: 255, 2: 122}).valuesOf(Channel.heartRate);
      expect(beats, [120, 121, 122]);
    });

    test('kanał, w którym są same zera, nie był mierzony', () {
      final recording = Recording.fromSamples([
        for (var second = 0; second < 3; second++)
          (
            time: _start.add(Duration(seconds: second)),
            values: {Channel.heartRate: 120.0, Channel.power: 0.0},
          ),
      ]);
      expect(recording.has(Channel.power), isFalse);
    });

    test('kilka pomiarów z długiego treningu to resztka, a nie kanał', () {
      final recording = Recording.fromSamples([
        for (var second = 0; second < 600; second++)
          (
            time: _start.add(Duration(seconds: second)),
            values: {
              Channel.heartRate: 120.0,
              if (second < 5) Channel.contactTime: 240.0,
            },
          ),
      ]);
      expect(recording.has(Channel.contactTime), isFalse);
    });

    test('zapis dłuższy niż doba to pomyłka', () {
      expect(
        () => _from({0: 120, 90000: 120}),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('średnie', () {
    test('kadencja bez postoju, a moc z postojem', () {
      final recording = Recording(
        activity: Activity.cycling,
        start: _start,
        channels: const {
          Channel.cadence: [90, 90, 0, 0],
          Channel.power: [200, 200, 0, 0],
        },
      );
      expect(recording.average(Channel.cadence), 90);
      expect(recording.average(Channel.power), 100);
      expect(recording.rangeOf(Channel.cadence)!.lowest, 90);
    });

    test('prędkość zgadza się z dystansem i czasem bez pauzy', () {
      // Dwie minuty po 3 m/s i minuta pauzy pośrodku.
      final recording = Recording.fromSamples([
        for (var second = 0; second <= 180; second++)
          if (second <= 60 || second > 120)
            (
              time: _start.add(Duration(seconds: second)),
              values: {
                Channel.distance: 3.0 * (second <= 60 ? second : second - 60),
              },
            ),
      ], activity: Activity.running);
      expect(recording.metersIn(), 360);
      expect(recording.average(Channel.speed), closeTo(3, 0.05));
      expect(recording.pausesIn(), const Duration(seconds: 60));
    });

    test('fragment bez pomiaru nie ma średniej', () {
      final recording = _from({0: 120, 100: 130, 101: 130});
      expect(recording.average(Channel.heartRate, rangeOf(20, 60)), isNull);
      expect(recording.rangeOf(Channel.heartRate, rangeOf(20, 60)), isNull);
      expect(recording.average(Channel.speed), isNull);
    });

    test('zmiana to różnica między końcem i początkiem', () {
      final recording = _from({
        for (var second = 0; second <= 60; second++) second: 120.0 + second,
      });
      expect(
        recording.rangeOf(Channel.heartRate, rangeOf(10, 50))!.change,
        35,
        reason: 'średnie z pięciu sekund na obu końcach',
      );
    });
  });

  test('wycięty fragment ma własny początek i te same wartości', () {
    final recording = recordingOf([(60, 0.4), (60, 0.9)]);
    final part = recording.cut(rangeOf(50, 80));
    expect(part.seconds, 30);
    expect(part.start, recording.start.add(const Duration(seconds: 50)));
    expect(
      part.valuesOf(Channel.speed),
      recording.valuesOf(Channel.speed).sublist(50, 80),
    );
  });

  test('wygładzanie nie zakleja przerw w pomiarze', () {
    final recording = _from({0: 100, 1: 130, 2: 160, 30: 160, 31: 160});
    final smooth = recording.smoothedOf(Channel.heartRate, 3);
    expect(smooth.take(3), [115, 130, 145]);
    expect(smooth[3], isNaN);
  });

  test('wysokość na bieżni nie ma wykresu', () {
    Recording on(Activity activity) => Recording(
      activity: activity,
      start: _start,
      channels: const {
        Channel.altitude: [100, 101],
        Channel.heartRate: [120, 121],
      },
    );
    expect(on(Activity.running).charted, [Channel.heartRate, Channel.altitude]);
    expect(on(Activity.treadmill).charted, [Channel.heartRate]);
  });

  group('zapis prędkości', () {
    test('w biegu to tempo, a na rowerze km/h', () {
      expect(SpeedUnit.perKilometer.format(4), '4:10/km');
      expect(SpeedUnit.perHalfKilometer.format(4), '2:05/500 m');
      expect(SpeedUnit.kilometersPerHour.format(9), '32,4 km/h');
    });

    test('postój nie ma tempa', () {
      expect(SpeedUnit.perKilometer.format(0.1), '–');
      expect(SpeedUnit.kilometersPerHour.format(0), '0,0 km/h');
    });

    test('po angielsku', () {
      currentLanguage = Language.english;
      addTearDown(() => currentLanguage = Language.polish);
      expect(SpeedUnit.kilometersPerHour.format(9), '32.4 km/h');
      expect(Channel.cadence.format(171, Activity.running), '171 spm');
    });
  });

  test('zaokrąglona wartość ma dokładność tego, co widać', () {
    const activity = Activity.cycling;
    for (final (channel, value, shown) in const [
      (Channel.heartRate, 171.6, 172.0),
      (Channel.oscillation, 6.34, 6.3),
      (Channel.stepLength, 1.236, 1.24),
      // 30,04 km/h widać jako 30,0.
      (Channel.speed, 30.04 / 3.6, 30 / 3.6),
    ]) {
      expect(channel.shown(value), closeTo(shown, 1e-9), reason: channel.name);
      expect(
        channel.plain(channel.shown(value), activity),
        channel.plain(value, activity),
      );
    }
  });

  test('jednostka kadencji zależy od dyscypliny', () {
    expect(Channel.cadence.format(105, Activity.stairs), '105 kroków/min');
    expect(Channel.cadence.format(90, Activity.cycling), '90 obr./min');
    expect(Channel.cadence.format(28, Activity.rowing), '28 pociągnięć/min');
  });
}
