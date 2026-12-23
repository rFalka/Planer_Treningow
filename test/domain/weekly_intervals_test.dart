import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/endurance_equipment.dart';
import 'package:planer_treningow/domain/endurance_protocol.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/protocol_notation.dart';
import 'package:planer_treningow/domain/protocol_table.dart';
import 'package:planer_treningow/domain/weekly_intervals.dart';

Matcher _throwsMessage(Pattern message) => throwsA(
  isA<ValidationException>().having(
    (error) => error.message,
    'komunikat',
    contains(message),
  ),
);

String _first(WeeklyIntervals weekly) =>
    formatParts(weekly.first, isMain: true);

Map<int, String> _changes(WeeklyIntervals weekly) => {
  for (final change in weekly.changes) change.fromWeek: change.describe(),
};

/// Tekst skopiowany z tabeli w PDF, z wierszami złamanymi tak jak tam.
const _vo2max = '''
Equipment Parameter Protocol
Incline Treadmill VO2max Warm-up (shared for all weeks):
6 minutes Z2 pace →
2 minutes Z4 pace →
1 minute target pace →
2 minutes Z2 pace
Cooldown (shared for all weeks):
8 minutes Z1 pace
Week 1: 6 x 120s, 120s recovery (Z1 pace)
Week 2: 8 x 120s, 150s
recovery (Z1 pace)
Week 3: 8 x 120s, 150s recovery (Z1 pace)
Week 4: 4 x 240s, 180s recovery (Z1 pace)
Incline set at 18% - adjust pace accordingly.
Both pace and incline remain the same for all
intervals in a session.
Cues:
-\u200b First two intervals should feel moderately
demanding, almost “too light”. The middle
intervals should feel demanding.
-\u200b Last two intervals should feel very demanding.
''';

void main() {
  group('część główna na tygodnie', () {
    test('zapis bez numerów obowiązuje przez cały blok', () {
      final weekly = WeeklyIntervals.parse(
        '10 min Z2 →\n5 × 3 min, 3 min Z1',
        weeks: (first: 5, count: 4),
      );
      expect(_first(weekly), '10 min Z2 → 5 × 3 min, przerwa 3 min Z1');
      expect(weekly.changes, isEmpty);
      expect(
        _first(WeeklyIntervals.parse('40 min Z2', weeks: null)),
        '40 min Z2',
      );
    });

    test('tygodnie bez zmian nie tworzą zmian', () {
      final weekly = WeeklyIntervals.parse(
        '''
Tydzień 1: 6 × 2 min, 2 min Z1
Tydzień 2: 6 × 120 s, przerwa 2 min Z1
Tyg. 3: 8 × 2 min, 2 min Z1
Week 4-6: 3 × 6 min,
W7: 2 × 10 min
''',
        weeks: (first: 1, count: 6),
      );
      expect(_first(weekly), '6 × 2 min, przerwa 2 min Z1');
      expect(_changes(weekly), {
        3: '8 × 2 min, przerwa 2 min Z1',
        4: '3 × 6 min',
      });
      expect(weekly.skippedWeeks, {7});
    });

    test('blok bierze z całej tabeli tylko swoje tygodnie', () {
      const table = '''
Week 1: 1 x 10 min
Week 3: 2 x 10 min
Week 5: 3 x 10 min
Week 6: 4 x 10 min
Week 9: 5 x 10 min''';
      final second = WeeklyIntervals.parse(table, weeks: (first: 4, count: 3));
      // W tygodniu 4 obowiązuje jeszcze zapis z trzeciego.
      expect(_first(second), '2 × 10 min');
      expect(_changes(second), {2: '3 × 10 min', 3: '4 × 10 min'});
      expect(second.skippedWeeks, {1, 3, 9});
    });

    test('tekst w polu wraca do tego samego protokołu', () {
      const weeks = (first: 7, count: 6);
      final weekly = WeeklyIntervals.parse('''
Tydzień 7: 6 × 2 min, 2 min Z1
Tydzień 8: 8 × 2 min, 2 min Z1
Tydzień 11: 4 × 4 min, 3 min Z1''', weeks: weeks);
      final text = WeeklyIntervals.format(
        weekly.first,
        weekly.changes,
        weeks: weeks,
      );
      expect(
        text,
        'Tydzień 7: 6 × 2 min, przerwa 2 min Z1\n'
        'Tydzień 8–10: 8 × 2 min, przerwa 2 min Z1\n'
        'Tydzień 11–12: 4 × 4 min, przerwa 3 min Z1',
      );
      final again = WeeklyIntervals.parse(text, weeks: weeks);
      expect(_first(again), _first(weekly));
      expect(_changes(again), _changes(weekly));
      // Bez tygodni w planie zostaje sam pierwszy zapis.
      expect(
        WeeklyIntervals.format(weekly.first, weekly.changes, weeks: null),
        '6 × 2 min, przerwa 2 min Z1',
      );
    });

    test('błędy mówią, którego tygodnia dotyczą', () {
      WeeklyIntervals read(String text) =>
          WeeklyIntervals.parse(text, weeks: (first: 2, count: 3));
      expect(() => read(''), _throwsMessage('Wpisz część główną'));
      expect(
        () => read('Tydzień 3: 6 × 2 min'),
        _throwsMessage('Podaj też tydzień 2'),
      );
      expect(
        () => read('Tydzień 2: 6 × 2 min\nTydzień 3: szybko'),
        _throwsMessage('Tydzień 3: Nie widzę długości'),
      );
      expect(
        () => read('Tydzień 2:\nTydzień 3: 5 min'),
        _throwsMessage('Tydzień 2: Wpisz część główną'),
      );
      expect(
        () => read('Tydzień 2: 5 min\nTydzień 2: 6 min'),
        _throwsMessage('Tydzień 2 jest dwa razy'),
      );
      expect(
        () => read('10 min Z2\nTydzień 2: 5 min'),
        _throwsMessage('odcinek bez numeru'),
      );
      expect(
        () => WeeklyIntervals.parse('Tydzień 1: 5 min', weeks: null),
        _throwsMessage('nie jest podzielony na tygodnie'),
      );
    });
  });

  group('tabela z PDF', () {
    test('rozdziela protokół na pola', () {
      final table = ProtocolTable.parse(_vo2max);
      expect(table.equipment, EnduranceEquipment.treadmill);
      expect(table.name, 'VO2max');
      expect(table.incline, 18);
      expect(
        formatParts(parseProtocolParts(table.warmUp)),
        '6 min Z2 → 2 min Z4 → 1 min tempo docelowe → 2 min Z2',
      );
      expect(formatParts(parseProtocolParts(table.coolDown)), '8 min Z1');
      final weekly = WeeklyIntervals.parse(
        table.main,
        weeks: (first: 1, count: 4),
      );
      expect(_first(weekly), '6 × 2 min, przerwa 2 min Z1');
      expect(_changes(weekly), {
        2: '8 × 2 min, przerwa 2 min 30 s Z1',
        4: '4 × 4 min, przerwa 3 min Z1',
      });
      expect(table.notes, [
        'Adjust pace accordingly.',
        'Both pace and incline remain the same for all intervals in a '
            'session.',
        'First two intervals should feel moderately demanding, almost “too '
            'light”. The middle intervals should feel demanding.',
        'Last two intervals should feel very demanding.',
      ]);
    });

    test('ciągły wysiłek bez rozgrzewki', () {
      final table = ProtocolTable.parse('''
Stair Climber Lactate
Threshold I
40 minutes at ~70% maximal heart rate (top end of zone
2)
''');
      expect(table.equipment, EnduranceEquipment.stairs);
      expect(table.name, 'Lactate Threshold I');
      expect(table.warmUp, isEmpty);
      expect(table.coolDown, isEmpty);
      expect(
        formatParts(parseProtocolParts(table.main, isMain: true)),
        '40 min 70% HRmax',
      );
      expect(table.notes, isEmpty);
    });

    test('po polsku', () {
      final table = ProtocolTable.parse('''
Wioślarz Interwały
Rozgrzewka: 5 min Z1 → 2 min Z3
Tydzień 1: 6 × 500 m, przerwa 2 min
Rozchodzenie: 5 min Z1
Wskazówki:
Równe tempo we wszystkich odcinkach.
''');
      expect(table.equipment, EnduranceEquipment.rower);
      expect(table.name, 'Interwały');
      expect(table.warmUp, '5 min Z1 → 2 min Z3');
      expect(table.main, 'Tydzień 1: 6 × 500 m, przerwa 2 min');
      expect(table.coolDown, '5 min Z1');
      expect(table.notes, ['Równe tempo we wszystkich odcinkach.']);
    });

    test('komórka skopiowana w jednym wierszu', () {
      final table = ProtocolTable.parse(_vo2max.replaceAll('\n', ' '));
      expect(table.equipment, EnduranceEquipment.treadmill);
      expect(table.name, 'VO2max');
      expect(formatParts(parseProtocolParts(table.coolDown)), '8 min Z1');
      final weekly = WeeklyIntervals.parse(
        table.main,
        weeks: (first: 1, count: 4),
      );
      expect(_changes(weekly).keys, [2, 4]);
      expect(table.incline, 18);
      expect(table.notes.first, startsWith('Adjust pace accordingly.'));
      expect(table.notes.last, contains('very demanding.'));
    });

    test('sprzęt w jednym wierszu z protokołem', () {
      final bike = ProtocolTable.parse('AirBike: 3 x (8 x 30 s, 30 s), 4 min');
      expect(bike.equipment, EnduranceEquipment.airBike);
      expect(bike.name, isEmpty);
      expect(bike.main, '3 x (8 x 30 s, 30 s), 4 min');

      final run = ProtocolTable.parse('Bieżnia 12,5% Podbiegi – 4-6-4 min Z4');
      expect(run.equipment, EnduranceEquipment.treadmill);
      expect(run.incline, 12.5);
      expect(run.name, 'Podbiegi');
      expect(run.main, '4-6-4 min Z4');

      final row = ProtocolTable.parse('Concept 2 6 x 500 m, 2 min');
      expect(row.equipment, EnduranceEquipment.rower);
      expect(row.main, '6 x 500 m, 2 min');

      // Bez nazwy sprzętu nie wiadomo, gdzie kończy się nagłówek.
      expect(ProtocolTable.parse('Bieg 40 min Z2').main, 'Bieg 40 min Z2');
    });

    test('sam zapis interwałów bez tabeli też wystarczy', () {
      final table = ProtocolTable.parse('6 x 120s, 120s recovery (Z1 pace)');
      expect(table.equipment, isNull);
      expect(table.name, isEmpty);
      expect(table.main, '6 x 120s, 120s recovery (Z1 pace)');
    });

    test('tekst bez części głównej jest błędem', () {
      expect(
        () => ProtocolTable.parse('Incline Treadmill VO2max'),
        _throwsMessage('Nie widzę tu części głównej'),
      );
    });
  });
}
