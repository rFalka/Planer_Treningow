import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/endurance_protocol.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/intensity.dart';
import 'package:planer_treningow/domain/length_cell.dart';
import 'package:planer_treningow/domain/protocol_draft.dart';
import 'package:planer_treningow/domain/protocol_notation.dart';
import 'package:planer_treningow/domain/protocol_template.dart';

import '../endurance.dart';

Matcher _throwsMessage(Pattern message) => throwsA(
  isA<ValidationException>().having(
    (error) => error.message,
    'komunikat',
    contains(message),
  ),
);

PartDraft _draft(String text) =>
    PartDraft.of(parseProtocolParts(text, isMain: true).single);

/// Szkic ćwiczenia z planu, w bloku o [weeks] tygodniach.
ProtocolDraft _draftOf(EnduranceExercise exercise, {int weeks = 4}) =>
    ProtocolDraft.of(
      exercise.protocol,
      changes: exercise.changes,
      weeks: (first: 1, count: weeks),
    );

String _week(ProtocolDraft draft, int week) => draft.read(week: week).summary;

void main() {
  group('długość w komórce', () {
    test('długość z planu ma najkrótszy zapis', () {
      String cell(String text) =>
          '${LengthCell.of(parseProtocolParts(text).single.steps(StepRole.work).single.length)}';
      expect(cell('2 min'), '2 min');
      expect(cell('60 s'), '1 min');
      expect(cell('90 s'), '90 s');
      expect(cell('3 min 30 s'), '3:30 min');
      expect(cell('30 s'), '30 s');
      expect(cell('75 min'), '75 min');
      expect(cell('800 m'), '800 m');
      expect(cell('5 km'), '5 km');
      expect(cell('1500 m'), '1500 m');
    });

    test('czyta minuty z ułamkiem i z dwukropkiem', () {
      final cases = {
        const LengthCell('2', LengthUnit.minutes): '2 min',
        const LengthCell('1,5', LengthUnit.minutes): '1 min 30 s',
        const LengthCell('1.5', LengthUnit.minutes): '1 min 30 s',
        const LengthCell(' 3:05 ', LengthUnit.minutes): '3 min 5 s',
        const LengthCell('1:30', LengthUnit.seconds): '1 min 30 s',
        const LengthCell('120', LengthUnit.seconds): '2 min',
        const LengthCell('400', LengthUnit.meters): '400 m',
        const LengthCell('1,5', LengthUnit.kilometers): '1500 m',
      };
      for (final MapEntry(key: cell, value: length) in cases.entries) {
        expect('${cell.read()}', length, reason: '$cell');
      }
    });

    test('błąd jest krótki, bo stoi pod komórką', () {
      final cases = {
        const LengthCell.empty(): 'Wpisz długość.',
        const LengthCell('abc', LengthUnit.minutes): 'Wpisz liczbę.',
        const LengthCell('0', LengthUnit.seconds): 'Wpisz liczbę.',
        const LengthCell('1:75', LengthUnit.minutes): 'Wpisz liczbę.',
        const LengthCell('1:30', LengthUnit.meters): 'Wpisz liczbę.',
        const LengthCell('601', LengthUnit.minutes): 'To za długo.',
        const LengthCell('301', LengthUnit.kilometers): 'To za długo.',
        LengthCell('9' * 400, LengthUnit.minutes): 'To za długo.',
        LengthCell('9' * 20, LengthUnit.seconds): 'To za długo.',
      };
      for (final MapEntry(key: cell, value: message) in cases.entries) {
        expect(cell.read, _throwsMessage(message), reason: '$cell');
      }
    });

    test('ułamek minuty zmienia się w minuty i sekundy', () {
      String tidied(String text, [LengthUnit unit = LengthUnit.minutes]) =>
          LengthCell(text, unit).tidied.text;
      expect(tidied('1,5'), '1:30');
      expect(tidied('0,75'), '0:45');
      expect(tidied('3'), '3');
      expect(tidied('2,0'), '2');
      expect(tidied('3:30'), '3:30');
      expect(tidied('1,5', LengthUnit.kilometers), '1,5');
      expect(tidied('x'), 'x');
      expect(tidied('9' * 400), '9' * 400);
    });
  });

  group('element', () {
    test('każdy układ wraca z komórek bez zmian', () {
      const texts = [
        '6 × 2 min, 2 min Z1',
        '6 × 2 min',
        '40 min 70% HRmax',
        '4-6-8-6-4 min Z4, 2 min Z1',
        '90-120-90 s Z5, 1 min',
        '1-2-1 km Z4, 400 m',
        '400-1000-400 m Z4, 2 min',
        '2 × 1-2-1 min, 1 min',
        '3 × (8 × 30 s, 30 s), 3 min Z1',
        '2 × (4-6-4 min, 1 min), 5 min',
        '2 × (2 × 4-6-4 min, 1 min), 5 min',
        '6 × 800 m 12,5 km/h, 90 s 6 km/h',
        '5 × (90 s Z5 + 3 min 30 s Z4), 3 min Z1',
        '3 × (5 × (30 s Z1 + 20 s Z3 + 10 s max)), 2 min Z1',
        '3 × (5 × (30 s Z1 + 10 s max), 1 min), 2 min Z1',
        '(10 min Z2 + 10 min RPE 5 + 10 min 90% FTP)',
        '(3 min Z5 / 2 min Z1 + 2 min Z5 / 80 s + 1 min)',
      ];
      for (final text in texts) {
        final part = parseProtocolParts(text, isMain: true).single;
        expect(PartDraft.of(part).read(), part, reason: text);
        expect(PartDraft.of(part).copy().read(), part, reason: text);
      }
    });

    test('nazwa mówi, jaki to układ', () {
      const names = {
        '6 × 2 min, 2 min Z1': 'Równe interwały',
        '6 × 800 m, 2 min': 'Interwały na dystans',
        '40 min': 'Ciągły wysiłek',
        '4-6-4 min, 1 min': 'Piramida',
        '3 × (8 × 30 s, 30 s), 3 min': 'Serie interwałów',
        '5 × (1 min Z5 + 2 min Z3), 1 min': 'Zmienne tempo',
        '5 × (1 min Z3 + 2 min Z5), 1 min': 'Zmienne tempo',
        // Powtarzany nie narasta, nawet gdy oba odcinki są tak samo ciężkie.
        '5 × (1 min Z3 + 2 min RPE 5)': 'Zmienne tempo',
        '(10 min Z2 + 10 min Z4 + 10 min Z3)': 'Zmienne tempo',
        '(10 min Z2 + 10 min Z3)': 'Narastający wysiłek',
        '(10 min Z2 + 10 min Z2 + 5 min Z4)': 'Narastający wysiłek',
        '(3 min / 2 min + 2 min)': 'Różne interwały',
      };
      names.forEach((text, name) => expect(_draft(text).name, name));
      expect(
        PartDraft.of(RestPart(SegmentLength.time(const Duration(minutes: 3))))
            .name,
        'Przerwa',
      );
    });

    test('krotność piramidy widać tylko, gdy plan ją ma', () {
      bool hasRepeats(String text) =>
          (_draft(text) as IntervalDraft).hasRepeats;
      expect(hasRepeats('3 × (8 × 30 s, 30 s), 3 min'), isTrue);
      expect(hasRepeats('2 × (4-6-4 min, 1 min), 5 min'), isFalse);
      expect(hasRepeats('2 × (2 × 4-6-4 min, 1 min), 5 min'), isTrue);
      expect(hasRepeats('4-6-4 min, 1 min'), isFalse);
    });

    test('po zmianie to ta sama pozycja na liście, a kopia to nowa', () {
      final draft = _draft('6 × 2 min, 2 min Z1') as IntervalDraft;
      final changed = draft.copyWith(repeats: '8');
      expect(changed.id, draft.id);
      expect(changed.read().repeats, 8);
      expect(draft.read().repeats, 6);
      expect(draft.copy().id, isNot(draft.id));
      final segment = SegmentDraft();
      expect(segment.withIntensity(ZoneIntensity(2)).id, segment.id);
      expect(SegmentDraft().id, isNot(segment.id));
    });

    test('puste komórki i złe liczby mają komunikaty', () {
      final intervals = _draft('6 × 2 min, 2 min Z1') as IntervalDraft;
      expect(
        () => intervals.copyWith(repeats: '').read(),
        _throwsMessage('Od 1 do 200'),
      );
      expect(
        () => intervals.copyWith(repeats: '201').read(),
        _throwsMessage('Od 1 do 200'),
      );
      expect(
        () => intervals
            .copyWith(lengths: [intervals.lengths.single.withText('')])
            .read(),
        _throwsMessage('Wpisz długość'),
      );
      // Przerwa bez długości to brak przerwy.
      final rest = intervals.rest;
      expect(
        intervals
            .copyWith(rest: rest.withLength(rest.length.withText('')))
            .read()
            .recovery,
        isNull,
      );
    });

    test('wspólna jednostka zmienia całą piramidę', () {
      final pyramid = _draft('30-60-30 s') as IntervalDraft;
      expect(
        pyramid.withUnit(LengthUnit.minutes).read().lengthsLabel,
        '30-60-30 min',
      );
    });

    test('przerwa i serie zmiennego tempa wymagają powtórzeń', () {
      final draft = _draft(
        '3 × (5 × (30 s Z1 + 10 s Z5), 1 min), 2 min',
      ) as SequenceDraft;
      expect((draft.isRepeated, draft.hasRoundRest), (true, true));
      final single = draft.copyWith(repeats: '1');
      expect((single.isRepeated, single.hasRoundRest), (false, false));
      expect('${single.read()}', '(30 s Z1 + 10 s Z5)');
    });
  });

  group('część główna w tygodniach', () {
    final exercise = endurance(
      '6 × 2 min, 2 min Z1',
      weeks: {3: '8 × 2 min, 2 min Z1'},
    );

    List<PartDraft> repeated(WeeklyDraft main, int week, String repeats) => [
      (main.inWeek(week).single as IntervalDraft).copyWith(repeats: repeats),
    ];

    test('tydzień bez własnej wersji ma poprzednią', () {
      final draft = _draftOf(exercise);
      expect(
        [for (var week = 1; week <= 4; week++) _week(draft, week)],
        [
          '6 × 2 min, przerwa 2 min Z1',
          '6 × 2 min, przerwa 2 min Z1',
          '8 × 2 min, przerwa 2 min Z1',
          '8 × 2 min, przerwa 2 min Z1',
        ],
      );
      expect(draft.main.starts, [1, 3]);
      expect(draft.main.sourceOf(4), 3);
      expect(draft.main.readChanges().single.fromWeek, 3);
    });

    test('zmiana przechodzi na dalsze tygodnie do następnej', () {
      final draft = _draftOf(exercise);
      final main = draft.main.withWeek(2, repeated(draft.main, 2, '7'));
      final changed = draft.copyWith(main: main);
      expect(
        [
          for (var week = 1; week <= 4; week++)
            (changed.read(week: week).main.single as IntervalPart).repeats,
        ],
        [6, 7, 8, 8],
      );
      expect(main.withoutWeek(3).readChanges().single.fromWeek, 2);
      expect(main.withoutWeek(1).starts, [1, 2, 3]);
    });

    test('poprawka pierwszego tygodnia trafia do tygodni bez zmian', () {
      final draft = _draftOf(exercise);
      final main = draft.main.withWeek(1, repeated(draft.main, 1, '5'));
      final changed = draft.copyWith(main: main);
      expect(_week(changed, 2), startsWith('5 ×'));
      expect(_week(changed, 3), startsWith('8 ×'));
    });

    test('wersja, która niczego nie zmienia, nie jest zmianą', () {
      final draft = _draftOf(exercise);
      final main = draft.main.withWeek(3, repeated(draft.main, 3, '6'));
      expect(main.isOwn(3), isFalse);
      expect(main.readChanges(), isEmpty);
      // Tak samo, gdy to wcześniejszy tydzień dogonił późniejszy.
      final caughtUp = draft.main.withWeek(1, repeated(draft.main, 1, '8'));
      expect(caughtUp.isOwn(3), isTrue);
      expect(caughtUp.readChanges(), isEmpty);
    });

    test('zmian spoza bloku nie ma w szkicu', () {
      expect(_draftOf(exercise, weeks: 2).main.starts, [1]);
      expect(ProtocolDraft.of(exercise.protocol).main.starts, [1]);
    });

    test('mówi, w którym tygodniu czegoś brakuje', () {
      final draft = _draftOf(exercise);
      expect(draft.main.firstInvalidWeek, isNull);
      expect(
        draft.main.withWeek(3, repeated(draft.main, 3, '')).firstInvalidWeek,
        3,
      );
      expect(draft.main.withWeek(2, const []).firstInvalidWeek, 2);
      expect(ProtocolDraft().main.firstInvalidWeek, 1);
    });
  });

  test('rozgrzewka z powtórzeniami staje się wierszami', () {
    final draft = ProtocolDraft.of(
      protocol('10 min', warmUp: '5 min Z2 → 3 × 20 s Z5, 40 s'),
    );
    expect(draft.warmUp.map((segment) => '$segment'), [
      '5 min Z2',
      '20 s Z5',
      '40 s null',
      '20 s Z5',
      '40 s null',
      '20 s Z5',
    ]);
    // Trening zostaje ten sam, odcinek po odcinku.
    expect(
      [
        for (final step in draft.read().steps)
          '${step.role} ${step.length} ${step.intensity}',
      ],
      [
        for (final step in protocol(
          '10 min',
          warmUp: '5 min Z2 → 3 × 20 s Z5, 40 s',
        ).steps)
          '${step.role} ${step.length} ${step.intensity}',
      ],
    );
  });

  group('lista elementów do dodania', () {
    test('każda pozycja daje się wpisać do komórek i odczytać', () {
      for (final template in [
        ...ProtocolTemplate.layouts,
        ...ProtocolTemplate.studied,
      ]) {
        final drafts = [for (final part in template.parts) PartDraft.of(part)];
        expect(
          [for (final draft in drafts) draft.read()],
          template.parts,
          reason: template.name,
        );
        expect(template.example, isNotEmpty);
      }
    });

    test('układ na karcie nazywa się tak jak na liście', () {
      for (final template in ProtocolTemplate.layouts) {
        expect(PartDraft.of(template.parts.single).name, template.name);
      }
    });

    test('protokół z badania podaje źródło', () {
      for (final template in ProtocolTemplate.studied) {
        expect(
          template.hint,
          matches(RegExp(r'^\S+ (19|20)\d\d: ')),
          reason: template.name,
        );
      }
    });
  });
}
