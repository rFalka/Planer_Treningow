import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/fit_reader.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/recording.dart';

import '../heart_rate.dart';
import '../recordings.dart';

final _start = DateTime.utc(2026, 12, 21, 17);

int _at(int second) => FitFile.secondsOf(_start.add(Duration(seconds: second)));

Duration _s(int seconds) => Duration(seconds: seconds);

/// Czyta plik z jednym treningiem.
Recording _read(FitFile file) => readRecordings(file.build()).single;

void main() {
  test('czyta wszystkie kanały w ich jednostkach', () {
    final file = FitFile()
      ..define(
        0,
        fields: const [
          (253, 4),
          (3, 1),
          (6, 2),
          (5, 4),
          (7, 2),
          (4, 1),
          (53, 1),
          (2, 2),
          (41, 2),
          (39, 2),
          (85, 2),
          (108, 2),
          (0, 4),
        ],
        types: const {0: FitFile.signed32},
      )
      ..define(1, message: 18, fields: const [(253, 4), (2, 4), (5, 1)]);
    for (var second = 0; second < 3; second++) {
      file.add(0, [
        (_at(second), 4),
        (150, 1),
        (3250, 2),
        (100000 + second * 325, 4),
        (240, 2),
        (85, 1),
        (64, 1),
        (3000, 2),
        (2425, 2),
        (872, 2),
        (12500, 2),
        (3150, 2),
        (597652000, 4),
      ]);
    }
    file.add(1, [(_at(3), 4), (_at(0), 4), (1, 1)]);
    final recording = _read(file);
    double? value(Channel channel) =>
        recording.valueAt(channel, const Duration(seconds: 1));

    expect(recording.activity, Activity.running);
    expect(value(Channel.heartRate), 150);
    expect(value(Channel.speed), 3.25);
    expect(value(Channel.distance), closeTo(1003.25, 0.001));
    expect(value(Channel.power), 240);
    // 85,5 kroku jednej nogi to 171 kroków obu.
    expect(value(Channel.cadence), 171);
    expect(value(Channel.altitude), 100);
    expect(value(Channel.contactTime), 242.5);
    expect(value(Channel.oscillation), 8.72);
    expect(value(Channel.stepLength), 1.25);
    expect(value(Channel.breathing), 31.5);
    expect(value(Channel.latitude), closeTo(50.0956, 0.001));
  });

  test('zapisany i odczytany trening jest taki sam', () {
    final recording = recordingOf(
      [(60, 0.5), (60, 0.9), (60, 0.3)],
      activity: Activity.cycling,
      channels: const {
        Channel.heartRate,
        Channel.speed,
        Channel.power,
        Channel.cadence,
      },
    );
    final read = readRecordings(fitFileOf(recording)).single;
    expect(read.activity, Activity.cycling);
    expect(read.start, recording.start);
    expect(read.seconds, recording.seconds);
    for (final (channel, precision) in [
      (Channel.heartRate, 0.0),
      (Channel.speed, 0.0005),
      (Channel.distance, 0.005),
      (Channel.power, 0.5),
      (Channel.cadence, 0.5),
    ]) {
      final (before, after) = (
        recording.valuesOf(channel),
        read.valuesOf(channel),
      );
      for (var second = 0; second < before.length; second++) {
        expect(
          after[second],
          closeTo(before[second], precision + 1e-9),
          reason: '$channel w sekundzie $second',
        );
      }
    }
  });

  test('dokładniejsze pola mają pierwszeństwo przed zwykłymi', () {
    final file = FitFile()
      ..define(0, fields: const [(253, 4), (6, 2), (73, 4), (2, 2), (78, 4)]);
    for (var second = 0; second < 3; second++) {
      file.add(0, [
        (_at(second), 4),
        // Zwykłe pole prędkości kończy się na 65 m/s i wtedy jest puste.
        (0xFFFF, 2),
        (4321, 4),
        (2500, 2),
        (2755, 4),
      ]);
    }
    final recording = _read(file);
    expect(recording.average(Channel.speed), 4.321);
    expect(recording.valueAt(Channel.altitude, Duration.zero), 51);
  });

  test('prędkość i droga upakowane w trzech bajtach', () {
    // Prędkość 3,00 m/s to 300 = 0x12C, a licznik drogi rośnie o 3 m = 48
    // szesnastych i po drodze się przekręca.
    final file = FitFile()..define(0, fields: const [(253, 4), (8, 3)]);
    for (var second = 0; second < 100; second++) {
      final counter = (4000 + second * 48) & 0xFFF;
      file.add(0, [
        (_at(second), 4),
        (0x2C | (0x1 | (counter & 0xF) << 4) << 8 | (counter >> 4) << 16, 3),
      ]);
    }
    final recording = _read(file);
    expect(recording.average(Channel.speed), 3);
    expect(recording.metersIn(), 297);
  });

  test('druga część pliku liczy drogę od nowa', () {
    // Plik sklejony z dwóch: każda część ma własny licznik drogi.
    FitFile part({required int from, required int counter}) {
      final file = FitFile()
        ..define(0, fields: const [(253, 4), (8, 3)])
        ..define(
          1,
          message: 18,
          fields: const [(253, 4), (2, 4), (7, 4), (5, 1)],
        );
      for (var second = 0; second < 20; second++) {
        // Trzy metry na sekundę to 48 szesnastych.
        final state = counter + second * 48;
        file.add(0, [
          (_at(from + second), 4),
          (0x2C | (0x1 | (state & 0xF) << 4) << 8 | (state >> 4) << 16, 3),
        ]);
      }
      return file
        ..add(1, [(_at(from + 20), 4), (_at(from), 4), (20000, 4), (1, 1)]);
    }

    final [first, second] = readRecordings(
      Uint8List.fromList([
        ...part(from: 0, counter: 100).build(),
        ...part(from: 600, counter: 1600).build(),
      ]),
    );
    for (final recording in [first, second]) {
      expect(recording.valueAt(Channel.distance, Duration.zero), 0);
      expect(recording.metersIn(), 57);
    }
  });

  test('dystans z samej prędkości i prędkość z samego dystansu', () {
    final speedOnly = FitFile()..define(0, fields: const [(253, 4), (6, 2)]);
    final distanceOnly = FitFile()..define(0, fields: const [(253, 4), (5, 4)]);
    for (var second = 0; second < 20; second++) {
      speedOnly.add(0, [(_at(second), 4), (2500, 2)]);
      distanceOnly.add(0, [(_at(second), 4), (second * 250, 4)]);
    }
    expect(_read(speedOnly).metersIn(rangeOf(5, 15)), 25);
    expect(
      _read(distanceOnly).valueAt(Channel.speed, const Duration(seconds: 10)),
      2.5,
    );
  });

  group('pola z aplikacji na zegarku', () {
    /// Plik z opisem pola numer 4 aplikacji 0 i z pomiarem [value].
    FitFile fileWith({
      required String name,
      required String units,
      int type = 0x84,
      int scale = 0xFF,
      int? replaces,
      int nativeValue = 0,
      int value = 210,
      int from = 0,
      bool isDescribed = true,
    }) {
      List<int> text(String value, int size) => [
        ...value.codeUnits,
        for (var index = value.length; index < size; index++) 0,
      ];
      final file = FitFile()
        ..define(
          1,
          message: 206,
          fields: const [
            (0, 1),
            (1, 1),
            (2, 1),
            (3, 12),
            (6, 1),
            (8, 8),
            (14, 2),
            (15, 1),
          ],
          types: const {3: FitFile.text, 8: FitFile.text},
        )
        ..addBytes(1, [
          ...[0, isDescribed ? 4 : 5, type],
          ...text(name, 12),
          scale,
          ...text(units, 8),
          ...(replaces == null ? [0xFF, 0xFF, 0xFF] : [20, 0, replaces]),
        ])
        ..define(0, fields: const [(253, 4), (7, 2)], extra: const [(4, 2)]);
      for (var second = from; second < from + 3; second++) {
        file.add(0, [(_at(second), 4), (nativeValue, 2), (value, 2)]);
      }
      return file;
    }

    test('zastępują zwykłe pole, które wskazują', () {
      final recording = _read(
        fileWith(name: 'Watts', units: 'Watts', replaces: 7, nativeValue: 5),
      );
      expect(recording.average(Channel.power), 210);
    });

    test('moc czytają się też z samej nazwy', () {
      expect(
        _read(fileWith(name: 'Power', units: 'Watts', nativeValue: 0xFFFF))
            .average(Channel.power),
        210,
      );
    });

    test('mają własny przelicznik i mogą być ujemne', () {
      expect(
        _read(fileWith(name: 'Power', units: 'Watts', scale: 10, value: 2105))
            .average(Channel.power),
        210.5,
      );
      expect(
        _read(
          fileWith(
            name: 'Height',
            units: 'm',
            type: 0x83,
            replaces: 2,
            value: 0x10000 - 5,
          ),
        ).average(Channel.altitude),
        -5,
      );
    });

    test('opis z jednej części pliku nie działa w następnej', () {
      final recording = readRecordings(
        Uint8List.fromList([
          ...fileWith(name: 'Power', units: 'Watts').build(),
          ...fileWith(
            name: 'Power',
            units: 'Watts',
            nativeValue: 5,
            from: 3,
            isDescribed: false,
          ).build(),
        ]),
      ).single;
      expect(recording.valuesOf(Channel.power), [210, 210, 210, 5, 5, 5]);
    });

    test('inne są pomijane', () {
      expect(
        _read(fileWith(name: 'Form Power', units: 'Watts', nativeValue: 5))
            .average(Channel.power),
        5,
      );
    });
  });

  group('sekundy, których zegarek nie zapisał', () {
    /// Plik z pomiarami tętna i mocy w podanych sekundach oraz z włączeniami
    /// i zatrzymaniami stopera.
    Recording read(
      List<(int second, int beats, int watts)> samples, {
      List<(int second, int type)> timer = const [],
    }) {
      final file = FitFile()
        ..define(0, fields: const [(253, 4), (3, 1), (7, 2)])
        ..define(1, message: 21, fields: const [(253, 4), (0, 1), (1, 1)]);
      for (final (second, type) in timer) {
        file.add(1, [(_at(second), 4), (0, 1), (type, 1)]);
      }
      for (final (second, beats, watts) in samples) {
        file.add(0, [(_at(second), 4), (beats, 1), (watts, 2)]);
      }
      return _read(file);
    }

    double? beatsAt(Recording recording, int second) =>
        recording.valueAt(Channel.heartRate, Duration(seconds: second));

    test('przy włączonym stoperze leżą na prostej, nawet przez minutę', () {
      final recording = read(
        const [(0, 180, 200), (60, 186, 200), (65, 186, 0), (90, 180, 210)],
        timer: const [(0, 0), (90, 4)],
      );
      expect(beatsAt(recording, 30), closeTo(183, 0.001));
      expect(recording.measured(Channel.heartRate, recording.whole).length, 91);
      // Moc nie rośnie stopniowo od zera, bo nikt tak nie rusza.
      expect(recording.valueAt(Channel.power, _s(80)), 0);
    });

    test('w pauzie zostają puste', () {
      final recording = read(
        const [(0, 180, 200), (10, 180, 200), (50, 120, 200), (60, 125, 200)],
        timer: const [(0, 0), (12, 1), (49, 0), (60, 4)],
      );
      expect(beatsAt(recording, 30), isNull);
      expect(beatsAt(recording, 5), 180);
    });

    test('dłuższa cisza to już brak pomiaru', () {
      final recording = read(
        const [(0, 180, 200), (61, 186, 200), (70, 186, 200)],
        timer: const [(0, 0)],
      );
      expect(beatsAt(recording, 30), isNull);
    });

    test('bez zdarzeń stopera uzupełnia się najwyżej 15 s', () {
      const samples = [(0, 180, 200), (15, 186, 200), (45, 186, 200)];
      final recording = read(samples);
      expect(beatsAt(recording, 5), closeTo(182, 0.001));
      expect(beatsAt(recording, 30), isNull);
    });

    test('trafiają też do tętna dołączonego do treningu', () {
      final file = FitFile()
        ..define(0)
        ..define(1, message: 21, fields: const [(253, 4), (0, 1), (1, 1)])
        ..add(1, [(_at(0), 4), (0, 1), (0, 1)])
        ..heartRate(_start, 150)
        ..heartRate(_start.add(const Duration(seconds: 40)), 170);
      final samples = readHeartRate(file.build());
      expect(
        [for (final sample in samples) sample.beats],
        [
          150, 155, 160, 165, 170, //
        ],
      );
    });
  });

  group('dyscypliny', () {
    test('zegarek podaje rodzaj treningu', () {
      for (final activity in [
        Activity.treadmill,
        Activity.rowing,
        Activity.stairs,
        Activity.walking,
        Activity.hiking,
        Activity.skiing,
      ]) {
        final recording = recordingOf([(60, 0.5)], activity: activity);
        expect(readRecordings(fitFileOf(recording)).single.activity, activity);
      }
    });

    test('pomiary sprzed startu stopera należą do treningu', () {
      final file = FitFile()
        ..define(0)
        ..define(
          1,
          message: 18,
          fields: const [(253, 4), (2, 4), (7, 4), (5, 1)],
        );
      for (var second = 0; second < 30; second++) {
        file.heartRate(_start.add(Duration(seconds: second)), 120);
      }
      file.add(1, [(_at(30), 4), (_at(10), 4), (20000, 4), (1, 1)]);
      expect(_read(file).seconds, 30);
    });

    test('plik z kilkoma treningami daje każdy osobno', () {
      final bike = recordingOf([(120, 0.6)], activity: Activity.cycling);
      final run = recordingOf([
        (90, 0.8),
      ], start: bike.end.add(const Duration(minutes: 1)));
      final [first, second] = readRecordings(fitFileWith([bike, run]));
      expect((first.activity, first.seconds), (Activity.cycling, 120));
      expect((second.activity, second.seconds), (Activity.running, 90));
    });

    test('strefa zmian w triathlonie to nie trening', () {
      final file = FitFile()
        ..define(0)
        ..define(
          1,
          message: 18,
          fields: const [(253, 4), (2, 4), (7, 4), (5, 1)],
        );
      for (var second = 0; second < 30; second++) {
        file.heartRate(_start.add(Duration(seconds: second)), 120);
      }
      file
        ..add(1, [(_at(20), 4), (_at(0), 4), (20000, 4), (2, 1)])
        ..add(1, [(_at(30), 4), (_at(20), 4), (10000, 4), (3, 1)]);
      final recording = readRecordings(file.build()).single;
      expect(recording.activity, Activity.cycling);
    });
  });

  test('strefy ustawione w zegarku', () {
    final zones = HeartRateZones(188, const [100, 130, 145, 160, 175]);
    final recording = recordingOf([(60, 0.5)], zones: zones);
    expect(readRecordings(fitFileOf(recording)).single.zones, zones);
  });

  test('strefy liczone od progu mleczanowego pamiętają go', () {
    HeartRateZones? zones({required int kind}) => _read(
      FitFile()
        ..define(0)
        ..heartRate(_start, 120)
        ..heartRate(_start.add(const Duration(seconds: 1)), 121)
        ..define(
          1,
          message: 216,
          fields: const [(6, 6), (10, 1), (11, 1), (13, 1)],
          types: const {6: 0x02},
        )
        ..addBytes(1, [120, 150, 160, 170, 180, 200, kind, 200, 180]),
    ).zones;
    expect(
      zones(kind: 3),
      HeartRateZones(200, const [120, 150, 160, 170, 180], threshold: 180),
    );
    // Przy strefach od tętna maksymalnego próg nic o nich nie mówi.
    expect(zones(kind: 1)!.threshold, isNull);
  });

  test('strefy w innym układzie niż w aplikacji są pomijane', () {
    final file = FitFile()
      ..define(0)
      ..heartRate(_start, 120)
      ..heartRate(_start.add(const Duration(seconds: 1)), 121)
      ..define(
        1,
        message: 216,
        fields: const [(6, 6), (11, 1)],
        types: const {6: 0x02},
      )
      ..addBytes(1, [120, 110, 145, 160, 175, 190, 190]);
    expect(_read(file).zones, isNull);
  });

  test('zegarek bez ustawionej daty daje się analizować', () {
    final file = FitFile()..define(0);
    final undated = DateTime.utc(1990, 7, 9);
    for (var second = 0; second < 5; second++) {
      file.heartRate(undated.add(Duration(seconds: second)), 150);
    }
    final recording = _read(file);
    expect(recording.hasDate, isFalse);
    expect(recording.average(Channel.heartRate), 150);
    // Do treningu z aplikacji nie da się go jednak dopasować.
    expect(
      () => readHeartRate(file.build()),
      throwsA(isA<ValidationException>()),
    );
  });

  test('przypadkowa data w uszkodzonym końcu nie psuje reszty', () {
    final file = FitFile()..define(0);
    for (var second = 0; second < 5; second++) {
      file.heartRate(_start.add(Duration(seconds: second)), 150);
    }
    file.heartRate(DateTime.utc(1999), 151);
    expect(_read(file).seconds, 5);
  });

  test('schody: kroki liczone podwójnie są poprawione', () {
    // Zegarek przeskakuje między 40 i 80 kroków jednej nogi.
    final file = FitFile()
      ..define(0, fields: const [(253, 4), (3, 1), (4, 1)])
      ..define(
        1,
        message: 18,
        fields: const [(253, 4), (2, 4), (5, 1), (6, 1)],
      );
    for (var second = 0; second < 300; second++) {
      file.add(0, [
        (_at(second), 4),
        (180, 1),
        (second ~/ 5 % 2 == 0 ? 40 : 80, 1),
      ]);
    }
    file.add(1, [(_at(300), 4), (_at(0), 4), (4, 1), (16, 1)]);
    final recording = _read(file);
    expect(recording.average(Channel.cadence), 80);
    expect(
      recording.uncorrected!.average(Channel.cadence),
      closeTo(120, 1),
      reason: 'zapis sprzed poprawki zostaje',
    );
  });

  test('plik bez pomiarów to czytelny błąd', () {
    final file = FitFile()
      ..define(0, message: 0, fields: const [(0, 1)])
      ..add(0, [(4, 1)]);
    expect(
      () => readRecordings(file.build()),
      throwsA(
        isA<ValidationException>().having(
          (error) => error.message,
          'message',
          contains('nie ma pomiarów'),
        ),
      ),
    );
  });
}
