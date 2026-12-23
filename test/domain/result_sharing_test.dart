import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/result_sharing.dart';
import 'package:planer_treningow/domain/skipped_workout.dart';
import 'package:planer_treningow/domain/training_week.dart';

import '../client_results.dart';
import '../heart_rate.dart';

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
    expect(sharing.sent['p']!.week, newer.week);
    expect(sharing.sent['p']!.at, newer.at);
    expect(sharing.sent['nowy'], older);
  });

  group('tętno dołączone po wysłaniu tygodnia', () {
    final plan = receivedPlan(id: 'p');
    CompletedWorkout workout(DateTime? addedAt) {
      final done = workoutFrom(plan, 'A', DateTime(2026, 12, 14, 18));
      return addedAt == null
          ? done
          : done.withHeartRate(
              trackOf(done.startedAt, [(60, 150)], addedAt: addedAt),
            );
    }

    final sentAt = DateTime(2026, 12, 18, 20);
    final later = sentAt.add(const Duration(minutes: 5));
    final sharing = const ResultSharing.none().withSent([
      'p',
    ], SentMark(week: week, at: sentAt));

    test('czeka na wysłanie, a dołączone wcześniej nie', () {
      expect(sharing.wasSent(workout(null)), isTrue);
      expect(sharing.wasSent(workout(sentAt)), isTrue);
      expect(sharing.wasSent(workout(later)), isFalse);
      // Kto nie wysyła tętna, nie ma czego dosyłać.
      expect(sharing.withHeartRate(false).wasSent(workout(later)), isTrue);
    });

    test('po ponownym wysłaniu już nie czeka', () {
      final again = sharing.withSent(['p'], SentMark(week: week, at: later));
      expect(again.wasSent(workout(later)), isTrue);
      // Także gdy trener ma już nowszy tydzień, a plik dołączono tuż przed
      // wysłaniem, więc po godzinie samych wyników.
      final next = sharing
          .withSent(['p'], SentMark(week: week.next, at: sentAt))
          .withSent([
            'p',
          ], SentMark(week: week, at: sentAt, heartRatesAt: later));
      expect(next.sent['p']!.week, week.next);
      expect(next.sent['p']!.at, sentAt);
      expect(next.sent['p']!.heartRatesAt, later);
      expect(next.wasSent(workout(later)), isTrue);
      final evenLater = later.add(const Duration(seconds: 1));
      expect(next.wasSent(workout(evenLater)), isFalse);
    });
  });

  test('równość obejmuje zgody, wysyłki i powody', () {
    const none = ResultSharing.none();
    final mark = SentMark(week: week, at: DateTime(2026, 12, 18));
    expect(ResultSharing(), none);
    expect(ResultSharing().hashCode, none.hashCode);
    for (final changed in [
      none.withSenderId('a'),
      none.withBodyWeight(true),
      none.withHeartRate(false),
      none.withReminders(false),
      none.withSent(['p'], mark),
      none.withReason([skipped], const SkipReason(SkipCause.noTime)),
    ]) {
      expect(changed, isNot(none));
    }
    expect(none.withSent(['p'], mark), none.withSent(['p'], mark));
    expect(mark.withHeartRatesAt(DateTime(2026, 12, 19)), isNot(mark));
  });
}
