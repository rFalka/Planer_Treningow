import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/endurance_protocol.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/intensity.dart';

import '../endurance.dart';

/// Odcinki części głównej jako „rola numer długość intensywność”.
List<String> _steps(String main) => [
  for (final step in protocol(main, warmUp: '', coolDown: '').steps)
    [
      step.role.name,
      if (step.interval > 0) '${step.interval}',
      if (step.repeat case (:final number, :final count)?) '$number/$count',
      '${step.length}',
      ?step.intensity?.toString(),
    ].join(' '),
];

String _half(String main) => protocol(main).halved.summary;

Matcher _throwsMessage(Pattern message) => throwsA(
  isA<ValidationException>().having(
    (error) => error.message,
    'komunikat',
    contains(message),
  ),
);

SegmentLength _minutes(int minutes) =>
    SegmentLength.time(Duration(minutes: minutes));

void main() {
  group('odcinki o różnej intensywności', () {
    test('przechodzą jeden w drugi, więc to jeden interwał', () {
      expect(_steps('2 × (1 min Z5 + 3 min Z4), 2 min Z1'), [
        'work 1 1 min Z5',
        'work 1 3 min Z4',
        'recovery 2 min Z1',
        'work 2 1 min Z5',
        'work 2 3 min Z4',
      ]);
      expect(protocol('5 × (1 min Z5 + 3 min Z4), 2 min').intervals, 5);
      expect(protocol('(10 min Z2 + 10 min Z3)').intervals, 1);
    });

    test('powtórzenia bez przerwy liczą się wewnątrz interwału', () {
      const text = '2 × (3 × (30 s Z1 + 10 s Z5)), 2 min';
      expect(protocol(text).intervals, 2);
      expect(_steps(text).take(7), [
        'work 1 1/3 30 s Z1',
        'work 1 1/3 10 s Z5',
        'work 1 2/3 30 s Z1',
        'work 1 2/3 10 s Z5',
        'work 1 3/3 30 s Z1',
        'work 1 3/3 10 s Z5',
        'recovery 2 min',
      ]);
      expect(_steps(text).last, 'work 2 3/3 10 s Z5');
    });

    test('przerwa w środku zaczyna nowy interwał', () {
      const text = '(3 min Z5 / 2 min Z1 + 2 min Z5 / 80 s Z1 + 1 min Z5)';
      expect(_steps(text), [
        'work 1 3 min Z5',
        'recovery 2 min Z1',
        'work 2 2 min Z5',
        'recovery 1 min 20 s Z1',
        'work 3 1 min Z5',
      ]);
      expect(protocol(text).intervals, 3);
    });

    test('w rozgrzewce i rozchodzeniu nie mają numerów', () {
      final steps = protocol(
        '10 min',
        warmUp: '2 × (1 min Z2 + 10 s Z5), 1 min',
      ).steps;
      expect(
        steps.take(5).map((step) => step.role),
        everyElement(StepRole.warmUp),
      );
      expect(steps.take(5).map((step) => step.interval), everyElement(0));
    });

    test('potrzebują co najmniej dwóch odcinków i jednego wysiłku', () {
      expect(
        () => SequencePart(stages: [Stage(_minutes(1))]),
        _throwsMessage('co najmniej dwa odcinki'),
      );
      expect(
        () => SequencePart(
          stages: [
            Stage(_minutes(1), isRest: true),
            Stage(_minutes(2), isRest: true),
          ],
        ),
        _throwsMessage('Same przerwy'),
      );
    });

    test('krótki zapis pokazuje sam wysiłek', () {
      String short(String main) => protocol(main).shortSummary;
      expect(
        short('3 × (5 × (30 s Z1 + 20 s Z3 + 10 s max)), 2 min'),
        '3 × 5 × (30 s + 20 s + 10 s)',
      );
      expect(short('(10 min Z2 + 5 min Z3)'), '10 min + 5 min');
      expect(short('(3 min Z5 / 2 min + 2 min Z5)'), '3 min + 2 min');
    });
  });

  group('przerwa między elementami', () {
    test('jest odpoczynkiem i nie zmienia numerów interwałów', () {
      expect(_steps('2 × 1 min, 30 s → przerwa 3 min Z1 → 5 min Z3'), [
        'work 1 1 min target pace',
        'recovery 30 s',
        'work 2 1 min target pace',
        'recovery 3 min Z1',
        'work 3 5 min Z3',
      ]);
    });

    test('nie trafia do krótkiego zapisu', () {
      expect(
        protocol('6 × 2 min, 2 min → przerwa 3 min → 20 min Z2').shortSummary,
        '6 × 2 min → 20 min',
      );
    });

    test('sama nie wystarczy na część główną', () {
      expect(
        () => EnduranceProtocol(main: [RestPart(_minutes(3))]),
        _throwsMessage('sama przerwa'),
      );
    });
  });

  group('serie', () {
    test('potrzebują co najmniej dwóch odcinków w każdej', () {
      final message = _throwsMessage('Seria musi mieć co najmniej dwa');
      expect(() => IntervalPart(lengths: [_minutes(2)], rounds: 3), message);
      expect(
        () => SequencePart(
          stages: [Stage(_minutes(1)), Stage(_minutes(2))],
          rounds: 3,
        ),
        message,
      );
    });

    test('tylko między nimi może być dłuższa przerwa', () {
      expect(
        () => IntervalPart(
          lengths: [_minutes(2)],
          repeats: 4,
          recovery: (length: _minutes(1), intensity: null),
          roundRecovery: (length: _minutes(3), intensity: null),
        ),
        _throwsMessage('wymaga co najmniej dwóch serii'),
      );
    });
  });

  group('połowa pracy', () {
    test('zmiennego tempa to mniej powtórzeń', () {
      expect(
        _half('5 × (90 s Z5 + 210 s Z4), 3 min Z1'),
        '3 × (1 min 30 s Z5 + 3 min 30 s Z4), przerwa 3 min Z1',
      );
      expect(
        _half('3 × (5 × (30 s Z1 + 10 s Z5)), 2 min Z1'),
        '3 × (3 × (30 s Z1 + 10 s Z5)), między seriami 2 min Z1',
      );
      expect(
        _half('3 × (2 × (30 s Z1 + 10 s Z5)), 2 min'),
        '3 × (30 s Z1 + 10 s Z5), przerwa 2 min',
      );
      expect(
        _half('2 × (3 min Z5 + 3 min Z4), 2 min'),
        '(3 min Z5 + 3 min Z4)',
      );
    });

    test('jednego ciągu to krótsze odcinki z tymi samymi przerwami', () {
      expect(
        _half('(10 min Z2 + 10 min Z3 + 5 min Z4)'),
        '(5 min Z2 + 5 min Z3 + 2 min 30 s Z4)',
      );
      expect(
        _half('(3 min Z5 / 2 min Z1 + 45 s Z5 / 30 s + 30 s Z5)'),
        '(1 min 30 s Z5 + przerwa 2 min Z1 + 25 s Z5 + przerwa 30 s + '
        '15 s Z5)',
      );
    });

    test('nie skraca przerwy między elementami', () {
      expect(
        _half('6 × 2 min, 2 min → przerwa 4 min Z1 → 20 min Z2'),
        '3 × 2 min, przerwa 2 min → przerwa 4 min Z1 → 10 min Z2',
      );
    });

    test('krótkiego odcinka jest naprawdę krótsza', () {
      SegmentLength seconds(int seconds) =>
          SegmentLength.time(Duration(seconds: seconds));
      expect(seconds(30).half, seconds(15));
      expect(seconds(90).half, seconds(45));
      expect(seconds(45).half, seconds(25));
      expect(seconds(150).half, seconds(90));
      expect(seconds(1).half, seconds(1));
      expect(SegmentLength.distance(200).half, SegmentLength.distance(100));
      expect(SegmentLength.distance(1000).half, SegmentLength.distance(500));
    });
  });

  group('intensywność', () {
    test('każda miara odpowiada którejś strefie', () {
      final cases = <Intensity, int?>{
        ZoneIntensity(2): 2,
        ZoneIntensity(3): 3,
        const TargetIntensity(): 4,
        HeartRateIntensity(60): 1,
        HeartRateIntensity(70): 2,
        HeartRateIntensity(71): 3,
        HeartRateIntensity(95): 5,
        PerceivedIntensity(2): 1,
        PerceivedIntensity(4): 2,
        PerceivedIntensity(5): 3,
        PerceivedIntensity(7): 4,
        PerceivedIntensity(10): 5,
        ThresholdIntensity(55): 1,
        ThresholdIntensity(75): 2,
        ThresholdIntensity(76): 3,
        ThresholdIntensity(100): 4,
        ThresholdIntensity(120): 5,
        const AllOutIntensity(): 5,
      };
      for (final MapEntry(key: intensity, value: level) in cases.entries) {
        expect(intensity.level, level, reason: '$intensity');
      }
    });

    test('procent mocy progowej to konkretne waty', () {
      expect(ThresholdIntensity(90).wattsFor(250), 225);
      expect(ThresholdIntensity(105).wattsFor(213), 224);
    });
  });
}
