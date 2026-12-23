import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/result_sharing.dart';
import 'package:planer_treningow/domain/skipped_workout.dart';
import 'package:planer_treningow/domain/training_week.dart';

void main() {
  final week = TrainingWeek.of(DateTime(2026, 12, 14));
  final skipped = SkippedWorkout(week: week, planId: 'p', workoutName: 'B');

  test('powód można zmienić i usunąć', () {
    const illness = SkipReason(SkipCause.illness);
    var sharing = const ResultSharing.none().withReason([skipped], illness);
    expect(sharing.explained(skipped).reason, illness);
    sharing = sharing.withReason([
      skipped,
    ], const SkipReason(SkipCause.other, 'Wyjazd'));
    expect(sharing.reasons, hasLength(1));
    expect(sharing.explained(skipped).reason!.label, 'Wyjazd');
    sharing = sharing.withReason([skipped], null);
    expect(sharing.reasons, isEmpty);
    expect(sharing.explained(skipped), skipped);
  });

  test('„Inny” bez opisu ma zwykłą nazwę', () {
    expect(const SkipReason(SkipCause.other).label, 'Inny');
    expect(const SkipReason(SkipCause.illness, 'grypa').label, 'Choroba');
  });

  test('w zdaniu własny powód zachowuje wielkie litery', () {
    expect(const SkipReason(SkipCause.noTime).inSentence, 'brak czasu');
    expect(
      const SkipReason(SkipCause.other, 'Urlop w Grecji').inSentence,
      'Urlop w Grecji',
    );
  });

  test('ponowne wysłanie starego tygodnia nie cofa znacznika', () {
    final newer = SentMark(week: week, at: DateTime(2026, 12, 18, 20));
    final older = SentMark(week: week.previous, at: DateTime(2026, 12, 19));
    final sharing = const ResultSharing.none().withSent(['p'], newer).withSent([
      'p',
      'nowy',
    ], older);
    expect(sharing.sent['p'], newer);
    expect(sharing.sent['nowy'], older);
  });

  test('równość obejmuje zgody, wysyłki i powody', () {
    const none = ResultSharing.none();
    final mark = SentMark(week: week, at: DateTime(2026, 12, 18));
    expect(ResultSharing(), none);
    expect(ResultSharing().hashCode, none.hashCode);
    for (final changed in [
      none.withSenderId('a'),
      none.withBodyWeight(true),
      none.withReminders(false),
      none.withSent(['p'], mark),
      none.withReason([skipped], const SkipReason(SkipCause.noTime)),
    ]) {
      expect(changed, isNot(none));
    }
    expect(none.withSent(['p'], mark), none.withSent(['p'], mark));
  });
}
