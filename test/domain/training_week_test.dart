import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/language.dart';
import 'package:planer_treningow/domain/training_week.dart';
import 'package:planer_treningow/domain/weekday.dart';

void main() {
  group('tydzień treningowy', () {
    test('zaczyna się w poniedziałek i kończy w niedzielę', () {
      for (var day = 14; day <= 20; day++) {
        final week = TrainingWeek.of(DateTime(2026, 12, day, 23, 59));
        expect(week.monday, DateTime(2026, 12, 14));
        expect(week.sunday, DateTime(2026, 12, 20));
      }
      expect(
        TrainingWeek.of(DateTime(2026, 12, 21)),
        isNot(TrainingWeek.of(DateTime(2026, 12, 20))),
      );
    });

    test('przechodzi przez koniec roku i zmianę czasu', () {
      final newYear = TrainingWeek.of(DateTime(2027));
      expect(newYear.monday, DateTime(2026, 12, 28));
      expect(newYear.sunday, DateTime(2027, 1, 3));
      // W Polsce czas zmienia się 28 marca 2027 i 25 października 2026.
      for (final date in [DateTime(2027, 3, 28), DateTime(2026, 10, 25)]) {
        final week = TrainingWeek.of(date);
        expect(week.sunday, date);
        expect(week.next.monday, date.add(const Duration(hours: 36)).midnight);
        expect(week.next.previous, week);
      }
    });

    test('porównuje tygodnie i podaje datę dnia', () {
      final week = TrainingWeek.of(DateTime(2026, 12, 16));
      expect(week.isBefore(week.next), isTrue);
      expect(week.isAfter(week.next), isFalse);
      expect(week.isAfter(week), isFalse);
      expect(week.dateOf(Weekday.friday), DateTime(2026, 12, 18));
      expect(week.contains(DateTime(2026, 12, 20, 22)), isTrue);
      expect(week.contains(DateTime(2026, 12, 21)), isFalse);
      expect({week, TrainingWeek.of(DateTime(2026, 12, 18))}, hasLength(1));
    });
  });

  group('dzień tygodnia', () {
    tearDown(() => currentLanguage = Language.polish);

    test('poznaje się po nazwie w obu językach', () {
      expect(Weekday.named('Środa'), Weekday.wednesday);
      expect(Weekday.named(' poniedziałek '), Weekday.monday);
      expect(Weekday.named('Friday'), Weekday.friday);
      expect(Weekday.named('Środa: nogi'), isNull);
      expect(Weekday.named(''), isNull);
    });

    test('jest w kolejności kalendarza i w języku aplikacji', () {
      expect(
        Weekday.values.map((day) => day.shortLabel).join(' '),
        'Pn Wt Śr Cz Pt So Nd',
      );
      currentLanguage = Language.english;
      expect(Weekday.wednesday.label, 'Wednesday');
      expect(
        Weekday.values.map((day) => day.shortLabel).join(' '),
        'Mo Tu We Th Fr Sa Su',
      );
    });
  });
}

extension on DateTime {
  DateTime get midnight => DateTime(year, month, day);
}
