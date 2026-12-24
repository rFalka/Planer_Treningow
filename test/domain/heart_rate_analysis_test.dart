import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/endurance_equipment.dart';
import 'package:planer_treningow/domain/endurance_progress.dart';
import 'package:planer_treningow/domain/endurance_result.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/heart_rate_analysis.dart';
import 'package:planer_treningow/domain/heart_rate_track.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/stair_machine.dart';

import '../endurance.dart';
import '../heart_rate.dart';

final _start = DateTime(2026, 12, 21, 18);
final _zones = HeartRateZones.fromMax(200);

Duration _s(int seconds) => Duration(seconds: seconds);

/// Protokół bez rozgrzewki i rozchodzenia, więc pierwszy odcinek to pierwszy
/// interwał.
EnduranceExercise _bare(
  String main, {
  EnduranceEquipment equipment = EnduranceEquipment.treadmill,
}) => endurance(main, equipment: equipment, warmUp: '', coolDown: '');

EnduranceEntry _entry(
  EnduranceExercise exercise,
  HeartRateTrack? track, {
  List<Lap>? laps,
  double? output,
  int? stepsPerMinute,
  int? effort,
}) => EnduranceEntry(
  date: _start,
  exercise: exercise,
  result: resultOf(
    exercise,
    startedAt: _start,
    laps: laps,
    output: output,
    stepsPerMinute: stepsPerMinute,
    effort: effort,
  ),
  heartRate: track,
);

/// Analiza protokołu [main] z tętnem podanym po kolei: tyle sekund z takim
/// tętnem.
HeartRateAnalysis _analyze(
  String main,
  List<(int seconds, int beats)> parts, {
  List<Lap>? laps,
  HeartRateZones? zones,
}) => HeartRateAnalysis.of(
  _entry(_bare(main), trackOf(_start, parts), laps: laps),
  zones: zones,
)!;

void main() {
  test('bez tętna z czasu protokołu nie ma analizy', () {
    final exercise = _bare('10 min');
    expect(HeartRateAnalysis.of(_entry(exercise, null)), isNull);
    final before = trackOf(_start.subtract(_s(100)), [(100, 120)]);
    expect(HeartRateAnalysis.of(_entry(exercise, before)), isNull);
    final after = trackOf(_start.add(_s(600)), [(100, 120)]);
    expect(HeartRateAnalysis.of(_entry(exercise, after)), isNull);
  });

  test('średnia i maksimum obejmują cały protokół i nic poza nim', () {
    final track = trackOf(_start.subtract(_s(60)), [
      (60, 60),
      (300, 100),
      (300, 150),
      (60, 200),
    ]);
    final analysis = HeartRateAnalysis.of(_entry(_bare('10 min'), track))!;
    expect(analysis.length, _s(600));
    expect(analysis.average, 125);
    expect(analysis.highest, 150);
    expect(analysis.missingShare, 0);
  });

  test('mówi, jakiej części zegarek nie zmierzył', () {
    final analysis = _analyze('10 min', [(300, 100), (150, 0), (150, 100)]);
    expect(analysis.missingShare, 0.25);
    // Zegarek włączony w połowie.
    final late = HeartRateAnalysis.of(
      _entry(_bare('10 min'), trackOf(_start.add(_s(300)), [(300, 100)])),
    )!;
    expect(late.missingShare, 0.5);
  });

  group('interwały', () {
    // Dwa razy 4 min z przerwą 3 min: 0–240, 240–420, 420–660.
    final analysis = _analyze('2 × 4 min, 3 min', [
      (200, 150),
      (40, 170),
      (30, 150),
      (60, 130),
      (90, 120),
      (200, 160),
      (40, 176),
      (120, 140),
    ]);

    test('mają średnie i maksymalne tętno', () {
      final [first, second] = analysis.intervals;
      expect(first.number, 1);
      expect(first.average, closeTo((200 * 150 + 40 * 170) / 240, 0.001));
      expect(first.highest, 170);
      expect(second.number, 2);
      expect(second.start, _s(420));
      expect(second.end, _s(660));
      expect(second.average, closeTo((200 * 160 + 40 * 176) / 240, 0.001));
      expect(second.highest, 176);
      expect(
        analysis.workAverage,
        closeTo((200 * 150 + 40 * 170 + 200 * 160 + 40 * 176) / 480, 0.001),
      );
    });

    test('spadek to różnica po 60 s, a najniższe jest z całej przerwy', () {
      final [first, second] = analysis.intervals;
      expect(analysis.dropTime, _s(60));
      expect(first.drop, 40);
      expect(first.lowestAfter, 120);
      expect(first.recovery, _s(180));
      // Po ostatnim nie ma przerwy, ale zegarek mierzył dalej.
      expect(second.drop, 36);
      expect(second.lowestAfter, isNull);
      expect(second.recovery, isNull);
      expect(analysis.averageDrop, 38);
    });
  });

  group('droga tętna w interwale', () {
    test('koniec to ostatnie 30 s, a w krótkim druga połowa', () {
      final long = _analyze('2 × 2 min, 1 min', [
        (90, 150), (30, 170), (60, 120), //
        (60, 150), (60, 180),
      ]);
      expect([for (final one in long.intervals) one.atEnd], [170, 180]);
      final short = _analyze('1 × 40 s', [(20, 100), (20, 140)]);
      expect(short.intervals.single.atEnd, 140);
    });

    test('odcinki bez przerwy między nimi to jeden interwał', () {
      final analysis = _analyze('2 × (1 min Z5 + 2 min Z4), 2 min Z1', [
        (60, 160), (120, 180), //
        (60, 140), (60, 120),
        (60, 170), (120, 190),
      ], zones: _zones);
      expect(analysis.intervals, hasLength(2));
      final [first, second] = analysis.intervals;
      expect((first.number, second.number), (1, 2));
      expect((first.start, first.duration), (_s(0), _s(180)));
      expect((second.start, second.duration), (_s(300), _s(180)));
      expect(first.recovery, _s(120));
      expect(first.plannedLength, '3 min');
      expect(first.average, closeTo(520 / 3, 0.01));
      expect(first.highest, 180);
      expect(first.lowestAfter, 120);
      expect(first.drop, 52);
      expect(second.timeNearMax, _s(120));
      expect(second.nearMaxAfter, _s(60));
    });

    test('przerwa wewnątrz elementu rozdziela interwały', () {
      final analysis = _analyze('(2 min Z5 / 1 min Z1 + 1 min Z5)', [
        (120, 170), (60, 130), (60, 180), //
      ]);
      expect(
        [for (final interval in analysis.intervals) interval.plannedLength],
        ['2 min', '1 min'],
      );
      expect(analysis.intervals.first.recovery, _s(60));
    });

    test('czas do 90% maksymalnego liczy się od początku interwału', () {
      // 90% z 200 to 180.
      final analysis = _analyze('3 × 2 min, 1 min', zones: _zones, [
        (75, 150), (45, 180), (60, 130), //
        (120, 179), (60, 190),
        (120, 185),
      ]);
      expect(
        [for (final one in analysis.intervals) one.nearMaxAfter],
        [_s(75), null, Duration.zero],
      );
      expect(analysis.workNearMax, _s(45 + 120));
      expect(analysis.timeNearMax, _s(45 + 60 + 120));
    });

    test('bez stref nie wiadomo, gdzie jest 90%', () {
      final analysis = _analyze('3 × 2 min, 1 min', [(480, 180)]);
      expect(analysis.intervals.first.nearMaxAfter, isNull);
      expect(analysis.workNearMax, isNull);
    });

    test('do porównania są tylko takie same i nieskrócone', () {
      final equal = _analyze('4 × 2 min, 1 min', [(660, 150)]);
      expect(equal.comparable, hasLength(4));
      expect(_analyze('4-6-4 min, 1 min', [(960, 150)]).comparable, isEmpty);
      expect(_analyze('2 × 4 min, 3 min', [(660, 150)]).comparable, isEmpty);
    });
  });

  group('spadek', () {
    test('po 2 min mierzy się tylko przy długich przerwach', () {
      final long = _analyze('2 × 3 min, 3 min', [
        (180, 180), (60, 160), (60, 140), (60, 130), //
        (180, 184), (60, 170), (60, 150), (60, 140),
      ]);
      expect((long.dropTime, long.longDropTime), (_s(60), _s(120)));
      // Okna 5 s wypadają na przełomie minut: 3 s z wyższego tętna, 2 z niższego.
      expect(long.intervals.first.drop, greaterThan(15));
      expect(long.intervals.first.longDrop, greaterThan(40));
      expect(long.averageLongDrop, greaterThan(long.averageDrop!));

      final short = _analyze('3 × 2 min, 90 s', [(540, 160)]);
      expect(short.longDropTime, isNull);
      expect(short.averageLongDrop, isNull);
    });

    test('przy krótkich przerwach mierzy się po 30 s', () {
      final analysis = _analyze('3 × 1 min, 45 s', [
        (60, 160),
        (20, 150),
        (25, 140),
        (60, 160),
        (20, 150),
        (25, 144),
        (60, 160),
        (60, 130),
      ]);
      expect(analysis.dropTime, _s(30));
      expect([for (final one in analysis.intervals) one.drop], [20, 16, 30]);
    });

    test('nie liczy się przy przerwach krótszych niż 30 s', () {
      final analysis = _analyze('3 × 1 min, 20 s', [(400, 160)]);
      expect(analysis.dropTime, isNull);
      expect(analysis.intervals.first.drop, isNull);
      expect(analysis.averageDrop, isNull);
      expect(analysis.intervals.first.lowestAfter, 160);
    });

    test('jedna skrócona przerwa nie zmienia pozostałych', () {
      final laps = [
        (step: 0, start: _s(0), duration: _s(60)),
        (step: 1, start: _s(60), duration: _s(10)),
        (step: 2, start: _s(70), duration: _s(60)),
        (step: 3, start: _s(130), duration: _s(120)),
        (step: 4, start: _s(250), duration: _s(60)),
        (step: 5, start: _s(310), duration: _s(120)),
        (step: 6, start: _s(430), duration: _s(60)),
      ];
      final analysis = _analyze('4 × 1 min, 2 min', [
        (130, 160),
        (120, 120),
        (60, 160),
        (120, 125),
        (60, 160),
      ], laps: laps);
      expect(analysis.dropTime, _s(60));
      expect(
        [for (final one in analysis.intervals) one.drop],
        [null, 40, 35, null],
      );
    });

    test('nie liczy się, gdy tętno jeszcze nie zmierzone albo rośnie', () {
      final rising = _analyze('2 × 1 min, 1 min', [
        (60, 150),
        (55, 155),
        (5, 156),
        (60, 160),
      ]);
      expect(rising.intervals.first.drop, lessThan(0));
      expect(rising.intervals.last.drop, isNull);
    });

    test('nie liczy się po pauzie ani między zmianami tempa', () {
      final laps = [
        (step: 0, start: _s(0), duration: _s(60)),
        // Pauza 30 s w pierwszym interwale.
        (step: 1, start: _s(90), duration: _s(60)),
        (step: 2, start: _s(150), duration: _s(60)),
      ];
      final paused = _analyze('2 × 1 min, 1 min', [(400, 150)], laps: laps);
      expect([for (final one in paused.intervals) one.drop], [null, 0]);
      final change = _analyze('2 min Z4 → 5 min Z2', [(600, 150)]);
      expect([for (final one in change.intervals) one.drop], [null, 0]);
    });

    test('po ciągłym wysiłku liczy się z rozchodzenia', () {
      final exercise = endurance('30 min Z2', warmUp: '', coolDown: '5 min Z1');
      final analysis = HeartRateAnalysis.of(
        _entry(exercise, trackOf(_start, [(1800, 150), (300, 118)])),
      )!;
      expect(analysis.intervals.single.drop, 32);
    });
  });

  group('dryf', () {
    test('w ciągłym wysiłku porównuje połowy po 10. minucie', () {
      final analysis = _analyze('30 min', [(600, 100), (600, 150), (600, 159)]);
      final drift = analysis.drift!;
      expect(drift.from, 150);
      expect(drift.to, 159);
      expect(drift.beats, 9);
      expect(drift.percent, closeTo(6, 0.001));
      expect(drift.intervals, isNull);
    });

    test('nie liczy się przy wysiłku krótszym niż 20 min', () {
      expect(_analyze('19 min', [(1200, 150)]).drift, isNull);
      expect(_analyze('20 min', [(1200, 150)]).drift!.beats, 0);
    });

    test('nie liczy się, gdy tętno idzie za terenem i postojami', () {
      List<(int, int)> waves(int size) => [
        (600, 130),
        for (var hill = 0; hill < 6; hill++) ...[
          (300, 140 + size),
          (300, 140 - size),
        ],
      ];
      expect(_analyze('70 min', waves(12)).drift, isNull);
      expect(_analyze('70 min', waves(3)).drift, isNotNull);
    });

    test('w interwałach porównuje końcówkę drugiego i ostatniego', () {
      final analysis = _analyze('4 × 2 min, 1 min', [
        (90, 120), (30, 140), (60, 110), //
        (90, 130), (30, 160), (60, 110),
        (90, 140), (30, 170), (60, 110),
        (90, 150), (30, 168),
      ]);
      final drift = analysis.drift!;
      expect((drift.from, drift.to), (160, 168));
      expect(drift.percent, 5);
      expect(drift.intervals, 4);
    });

    test('w krótkich odcinkach liczy się druga połowa', () {
      final analysis = _analyze('3 × 30 s, 30 s', [
        (60, 140), //
        (15, 150), (15, 160), (30, 140),
        (15, 150), (15, 176),
      ]);
      expect((analysis.drift!.from, analysis.drift!.to), (160, 176));
    });

    test('wymaga trzech takich samych odcinków', () {
      expect(_analyze('2 × 4 min, 3 min', [(660, 150)]).drift, isNull);
      expect(_analyze('4-6-4 min, 1 min', [(960, 150)]).drift, isNull);
      expect(
        _analyze('2 min Z4 → 2 min Z3 → 2 min Z4', [(360, 150)]).drift,
        isNull,
      );
      expect(_analyze('3 × 4 min, 3 min', [(1080, 150)]).drift, isNotNull);
    });

    test('nie liczy odcinka skończonego przed czasem', () {
      final laps = [
        (step: 0, start: _s(0), duration: _s(120)),
        (step: 1, start: _s(120), duration: _s(60)),
        (step: 2, start: _s(180), duration: _s(120)),
        (step: 3, start: _s(300), duration: _s(60)),
        (step: 4, start: _s(360), duration: _s(120)),
        (step: 5, start: _s(480), duration: _s(60)),
        (step: 6, start: _s(540), duration: _s(20)),
      ];
      final beats = [(300, 150), (180, 156), (80, 100)];
      final drift = _analyze('4 × 2 min, 1 min', beats, laps: laps).drift!;
      expect((drift.from, drift.to, drift.intervals), (150, 156, 3));
    });

    test('nie liczy się z wysiłku, który miał narastać', () {
      const beats = [(1200, 140), (1200, 146), (1200, 152)];
      expect(
        _analyze('(20 min Z2 + 20 min Z3 + 20 min Z4)', beats).drift,
        isNull,
      );
      expect(_analyze('60 min Z2', beats).drift, isNotNull);
    });

    test('przy zmiennym tempie porównuje takie same interwały', () {
      final analysis = _analyze('3 × (1 min Z5 + 1 min Z4), 1 min', [
        (120, 150), (60, 110), //
        (120, 160), (60, 110),
        (120, 168),
      ]);
      expect((analysis.drift!.from, analysis.drift!.to), (160, 168));
      expect(
        _analyze('1 min Z5 → 2 × (1 min Z5 + 1 min Z4), 1 min', [
          (360, 150),
        ]).comparable,
        isEmpty,
      );
    });

    test('przy dwóch długich odcinkach pochodzi z dłuższego', () {
      final analysis = _analyze('20 min Z2 → 25 min Z3', [
        (1200, 120), //
        (600, 130), (450, 140), (450, 147),
      ]);
      expect((analysis.drift!.from, analysis.drift!.to), (140, 147));
    });
  });

  group('strefy', () {
    test('czas w strefach, powyżej 90% i obciążenie', () {
      final analysis = _analyze('2 × 5 min, 5 min', zones: _zones, [
        (60, 99),
        (60, 100),
        (60, 139),
        (60, 140),
        (60, 179),
        (300, 120),
        (120, 180),
        (180, 200),
      ]);
      // Granice przy tętnie maksymalnym 200: 100, 120, 140, 160 i 180.
      expect(analysis.timeInZones, [
        _s(60),
        _s(60),
        _s(360),
        _s(60),
        _s(60),
        _s(300),
      ]);
      expect(analysis.timeNearMax, _s(300));
      expect(
        [for (final one in analysis.intervals) one.timeNearMax],
        [Duration.zero, _s(300)],
      );
      expect(analysis.trimp, 1 * 1 + 6 * 2 + 1 * 3 + 1 * 4 + 5 * 5);
    });

    test('TRIMP nie zależy od tego, jak zegarek dzieli strefy', () {
      final beats = [(600, 170)];
      // Granice od progu mleczanowego: 170 to w nich dopiero Z2.
      final threshold = HeartRateZones(200, const [120, 165, 175, 185, 195]);
      final usual = _analyze('10 min', beats, zones: _zones);
      final shifted = _analyze('10 min', beats, zones: threshold);
      expect(usual.trimp, 40);
      expect(shifted.trimp, usual.trimp);
      expect(shifted.timeInZones![2], _s(600));
    });

    test('bez tętna maksymalnego nie ma ich wcale', () {
      final analysis = _analyze('10 min Z2', [(600, 150)]);
      expect(analysis.timeInZones, isNull);
      expect(analysis.timeNearMax, isNull);
      expect(analysis.trimp, isNull);
      expect(analysis.targetShares, isNull);
      expect(analysis.intervals.single.timeNearMax, isNull);
    });

    test('krótkie odcinki zmiennego tempa nie mówią o trafieniu w strefę', () {
      final analysis = _analyze('2 × (30 s Z1 + 2 min Z4), 1 min', [
        (30, 165),
        (120, 170),
        (60, 130),
        (30, 165),
        (120, 150),
      ], zones: _zones);
      expect(analysis.targetShares, (below: 0.5, inside: 0.5, above: 0.0));
      // Zwykłe interwały liczą się także krótkie.
      expect(
        _analyze('2 × 30 s Z4, 30 s', [
          (90, 170),
        ], zones: _zones).targetShares?.inside,
        1,
      );
    });

    test('czas w zaplanowanej strefie liczy się tylko z wysiłku w Z', () {
      final analysis = _analyze('2 × 5 min Z4, 5 min Z1', zones: _zones, [
        (75, 150),
        (225, 165),
        (300, 170),
        (150, 165),
        (150, 185),
      ]);
      expect(analysis.targetShares, (
        below: 75 / 600,
        inside: 375 / 600,
        above: 150 / 600,
      ));
      expect(
        _analyze('10 min 85%', [(600, 170)], zones: _zones).targetShares,
        isNull,
      );
    });
  });

  group('praca na jedno uderzenie', () {
    BeatOutput? perBeat(
      EnduranceEquipment equipment, {
      double? output,
      int? stepsPerMinute,
      StairMachine? machine,
    }) => HeartRateAnalysis.of(
      _entry(
        _bare('10 min', equipment: equipment),
        trackOf(_start, [(600, 150)]),
        output: output,
        stepsPerMinute: stepsPerMinute,
      ),
      machine: machine,
    )!.perBeat;

    test('zależy od tego, co pokazuje sprzęt', () {
      // 12 km/h to 200 m na minutę.
      expect(
        perBeat(EnduranceEquipment.treadmill, output: 12)!.label,
        '1,33 m',
      );
      // 2:00 na 500 m to 250 m na minutę.
      expect(perBeat(EnduranceEquipment.rower, output: 120)!.label, '1,67 m');
      // 250 W to 15 000 J na minutę.
      expect(perBeat(EnduranceEquipment.bike, output: 250)!.label, '100 J');
      expect(perBeat(EnduranceEquipment.treadmill), isNull);
    });

    test('na schodach potrzebuje przewyższenia', () {
      const machine = StairMachine.technogymClimb;
      final climb = perBeat(
        EnduranceEquipment.stairs,
        output: 8,
        stepsPerMinute: 60,
        machine: machine,
      )!;
      expect(
        climb.value,
        closeTo(machine.climb(stepsPerMinute: 60, minutes: 1) / 150, 1e-9),
      );
      expect(climb.label, endsWith(' cm'));
      expect(perBeat(EnduranceEquipment.stairs, output: 8), isNull);
    });
  });

  test('fragment wykresu ma średnią, skrajne i zmianę', () {
    final analysis = _analyze('10 min', [
      (100, 120),
      (100, 150),
      (50, 0),
      (350, 140),
    ]);
    final range = analysis.rangeBetween(_s(50), _s(200))!;
    expect(range.average, closeTo((50 * 120 + 100 * 150) / 150, 0.001));
    expect((range.lowest, range.highest, range.change), (120, 150, 30));
    expect(analysis.rangeBetween(_s(200), _s(250)), isNull);
    expect(analysis.rangeBetween(_s(100), _s(102))!.change, 0);
    expect(analysis.beatsBetween(_s(199), _s(201)), [150, 0]);
  });
}
