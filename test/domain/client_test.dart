import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/client.dart';
import 'package:planer_treningow/domain/completed_workout.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/identifier.dart';
import 'package:planer_treningow/domain/result_sharing.dart';
import 'package:planer_treningow/domain/skipped_workout.dart';
import 'package:planer_treningow/domain/training_week.dart';
import 'package:planer_treningow/domain/week_results.dart';

import '../client_results.dart';
import '../heart_rate.dart';

DateTime _day(int day, [int hour = 18]) => DateTime(2026, 12, day, hour);

final _plan = receivedPlan();

CompletedWorkout _done(String name, int day, {String comment = ''}) =>
    workoutFrom(_plan, name, _day(day), bodyWeightKg: 80, comment: comment);

SkippedWorkout _skipped(String name, int day, [SkipCause? cause]) =>
    SkippedWorkout(
      week: TrainingWeek.of(_day(day)),
      planId: 'plan-trenera',
      workoutName: name,
      reason: cause == null ? null : SkipReason(cause),
    );

ClientReport _report(
  List<CompletedWorkout> workouts, {
  List<SkippedWorkout> skipped = const [],
  String sender = 'telefon-anny',
  String name = 'Anna Nowak',
  int sentOn = 20,
  HeartRateZones? zones,
}) => ClientReport(
  senderId: sender,
  name: name,
  sentAt: _day(sentOn, 20),
  workouts: workouts,
  skipped: skipped,
  heartRateZones: zones,
);

/// Trening z tętnem [beats] przez minutę.
CompletedWorkout _measured(String name, int day, int beats) =>
    _done(name, day).withHeartRate(trackOf(_day(day), [(60, beats)]));

/// Tygodnie jako „14: A B, bez C (Choroba)”.
List<String> _weeks(Client client) => [
  for (final week in client.weeks)
    '${week.week.monday.day}: '
        '${week.done.map((workout) => workout.workoutName).join(' ')}'
        '${week.skipped.map((skipped) => ', bez ${skipped.workoutName}'
            '${skipped.reason == null ? '' : ' (${skipped.reason!.label})'}').join()}',
];

void main() {
  group('wyniki do wysłania', () {
    final week = WeekResults(
      week: TrainingWeek.of(_day(14)),
      done: [_done('B', 16), _done('A', 14)],
      skipped: [_skipped('C', 14)],
    );

    ClientReport report(ResultSharing sharing) => ClientReport.of(
      [week],
      sharing: sharing,
      name: '  Anna   Nowak ',
      sentAt: _day(20),
    );

    test('masa ciała idzie tylko za zgodą', () {
      final sharing = const ResultSharing.none().withSenderId('abc');
      expect(report(sharing).workouts.map((workout) => workout.bodyWeightKg), [
        null,
        null,
      ]);
      expect(
        report(sharing.withBodyWeight(true)).workouts.first.bodyWeightKg,
        80,
      );
    });

    test('tętno i strefy idą, dopóki podopieczny tego nie wyłączy', () {
      final zones = HeartRateZones.fromMax(190);
      ClientReport sent(CompletedWorkout workout, ResultSharing sharing) =>
          ClientReport.of(
            [
              WeekResults(week: TrainingWeek.of(_day(14)), done: [workout]),
            ],
            sharing: sharing,
            name: 'Anna',
            sentAt: _day(20),
            zones: zones,
          );
      final sharing = const ResultSharing.none().withSenderId('abc');
      final measured = _measured('A', 14, 150);

      final full = sent(measured, sharing);
      expect(full.workouts.single.heartRate, measured.heartRate);
      expect(full.heartRateZones, zones);
      final without = sent(measured, sharing.withHeartRate(false));
      expect(without.workouts.single.heartRate, isNull);
      expect(without.heartRateZones, isNull);
      // Same strefy, bez żadnego wykresu, nic trenerowi nie mówią.
      expect(sent(_done('A', 14), sharing).heartRateZones, isNull);
    });

    test('ma całe tygodnie i podpis bez zbędnych spacji', () {
      final sent = report(const ResultSharing.none().withSenderId('abc'));
      expect(sent.name, 'Anna Nowak');
      expect(sent.weeks.single.planned, 3);
      expect(sent.weeks.single.done.first.workoutName, 'A');
    });

    test('wymagają nadawcy, podpisu i treści', () {
      expect(
        () => report(const ResultSharing.none()),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => _report([_done('A', 14)], name: '  '),
        throwsA(isA<ValidationException>()),
      );
      expect(() => _report([]), throwsA(isA<ValidationException>()));
      expect(_report([], skipped: [_skipped('A', 14)]).weeks, hasLength(1));
    });

    test('losowy identyfikator pasuje do zapisu i się nie powtarza', () {
      final ids = {for (var i = 0; i < 200; i++) randomIdentifier()};
      expect(ids, hasLength(200));
      expect(ids.every(isIdentifier), isTrue);
      expect(randomIdentifier(Random(1)), randomIdentifier(Random(1)));
    });
  });

  group('łączenie wyników', () {
    final first = Client.from(
      _report([_done('A', 14), _done('B', 16)], skipped: [_skipped('C', 14)]),
      id: 'anna',
    );

    test('nowa osoba dostaje podpis z wiadomości', () {
      expect(first.name, 'Anna Nowak');
      expect(first.senderIds, {'telefon-anny'});
      expect(_weeks(first), ['14: A B, bez C']);
    });

    test('ta sama wiadomość drugi raz nic nie zmienia', () {
      final again = first.receive(
        _report([_done('A', 14), _done('B', 16)], skipped: [_skipped('C', 14)]),
      );
      expect(again.hasSameResultsAs(first), isTrue);
      expect(again.workouts, hasLength(2));
    });

    test('następny tydzień się dokłada, a nazwa od trenera zostaje', () {
      final next = first
          .renamed(' Ania ')
          .receive(_report([_done('A', 21)], name: 'Anna N.', sentOn: 27));
      expect(next.name, 'Ania');
      expect(_weeks(next), ['21: A', '14: A B, bez C']);
      expect(next.lastReportAt, _day(27, 20));
      expect(first.countNewIn(next.workouts), 1);
    });

    test('nadrobiony trening przestaje być opuszczony', () {
      final next = first.receive(
        _report([_done('A', 14), _done('B', 16), _done('C', 19)], sentOn: 21),
      );
      expect(_weeks(next), ['14: A B C']);
    });

    test('nowsza wiadomość wygrywa także wtedy, gdy przyszła pierwsza', () {
      final newer = _report([
        _done('A', 14, comment: 'Bark w porządku'),
        _done('B', 16),
        _done('C', 19),
      ], sentOn: 21);
      final older = _report(
        [_done('A', 14, comment: 'Bolał bark'), _done('B', 16)],
        skipped: [_skipped('C', 14, SkipCause.noTime)],
      );
      for (final reports in [
        [newer, older],
        [older, newer],
      ]) {
        final client = Client.from(
          reports.first,
          id: 'anna',
        ).receive(reports.last);
        expect(_weeks(client), ['14: A B C']);
        expect(client.weeks.single.done.first.comment, 'Bark w porządku');
        expect(client.lastReportAt, _day(21, 20));
      }
    });

    test('powód nie ginie, gdy nowsza wiadomość go nie ma', () {
      final withReason = Client.from(
        _report(
          [_done('A', 14)],
          skipped: [_skipped('B', 14, SkipCause.illness), _skipped('C', 14)],
        ),
        id: 'anna',
      );
      final next = withReason.receive(
        _report(
          [_done('A', 14)],
          skipped: [_skipped('B', 14), _skipped('C', 14, SkipCause.fatigue)],
          sentOn: 21,
        ),
      );
      expect(_weeks(next), ['14: A, bez B (Choroba), bez C (Zmęczenie)']);
    });

    test('nowy telefon bez historii nie kasuje zrobionych treningów', () {
      final newPhone = first.receive(
        _report(
          [_done('C', 18)],
          skipped: [_skipped('A', 14), _skipped('B', 14)],
          sender: 'nowy-telefon',
          sentOn: 21,
        ),
      );
      expect(_weeks(newPhone), ['14: A B C']);
      expect(newPhone.senderIds, {'telefon-anny', 'nowy-telefon'});
    });

    test('dołączone później tętno dochodzi do znanego treningu', () {
      final next = first.receive(
        _report(
          [_measured('A', 14, 150), _done('B', 16)],
          skipped: [_skipped('C', 14)],
          sentOn: 21,
        ),
      );
      expect(next.workouts.last.heartRate!.beats.first, 150);
      expect(next.hasSameResultsAs(first), isFalse);
      expect(first.countNewIn(next.workouts), 0);
      // Poprawiony plik zastępuje poprzedni, także gdy wiadomości przyjdą
      // w odwrotnej kolejności.
      final corrected = _report([_measured('A', 14, 160)], sentOn: 22);
      final earlier = _report([_measured('A', 14, 150)], sentOn: 21);
      for (final reports in [
        [corrected, earlier],
        [earlier, corrected],
      ]) {
        final client = first.receive(reports.first).receive(reports.last);
        expect(client.workouts.last.heartRate!.beats.first, 160);
      }
    });

    test('wiadomość bez tętna go nie kasuje', () {
      final measured = Client.from(
        _report([_measured('A', 14, 150)]),
        id: 'anna',
      );
      final next = measured.receive(
        _report([_done('A', 14, comment: 'Ciężko')], sentOn: 21),
      );
      expect(next.workouts.single.heartRate, isNotNull);
      expect(next.workouts.single.comment, 'Ciężko');
    });

    test('strefy bierze z najnowszej wiadomości, która je ma', () {
      final zones = HeartRateZones.fromMax(190);
      final newer = HeartRateZones.fromMax(195);
      ClientReport report(int sentOn, HeartRateZones? zones) =>
          _report([_done('A', 14)], sentOn: sentOn, zones: zones);

      final client = Client.from(report(20, zones), id: 'anna');
      expect(client.heartRateZones, zones);
      expect(client.receive(report(21, null)).heartRateZones, zones);
      expect(client.receive(report(21, newer)).heartRateZones, newer);
      expect(client.receive(report(19, newer)).heartRateZones, zones);
      expect(first.receive(report(19, newer)).heartRateZones, newer);
      expect(
        client.receive(report(21, newer)).hasSameResultsAs(client),
        isFalse,
      );
      expect(
        first
            .receive(report(21, newer))
            .receive(report(22, null))
            .heartRateZones,
        newer,
      );
      // Trener może je poprawić, a zmiana nazwy ich nie rusza.
      final corrected = client.withHeartRateZones(newer).renamed('Ania');
      expect(corrected.heartRateZones, newer);
      expect(corrected.withHeartRateZones(null).heartRateZones, isNull);
      expect(corrected.withHeartRateZones(null).name, 'Ania');
      // Kopia zapasowa tylko uzupełnia.
      expect(corrected.completedWith(client).heartRateZones, newer);
      expect(first.completedWith(client).heartRateZones, zones);
    });

    test('poprawka stref od trenera zostaje, dopóki podopieczny ich nie '
        'zmieni', () {
      final wrong = HeartRateZones.fromMax(180);
      final corrected = HeartRateZones.fromMax(195);
      final changed = HeartRateZones.fromMax(192);
      ClientReport report(int sentOn, HeartRateZones zones) =>
          _report([_done('A', 14)], sentOn: sentOn, zones: zones);

      final client = Client.from(
        report(20, wrong),
        id: 'anna',
      ).withHeartRateZones(corrected);
      final next = client.receive(report(27, wrong));
      expect(next.heartRateZones, corrected);
      expect(next.hasSameResultsAs(client), isTrue);
      expect(next.receive(report(28, changed)).heartRateZones, changed);
      // Usunięte przez trenera wracają z następną wiadomością.
      expect(
        client
            .withHeartRateZones(null)
            .receive(report(27, wrong))
            .heartRateZones,
        wrong,
      );
    });

    test('kopia zapasowa tylko uzupełnia', () {
      final backup = Client(
        id: 'z-kopii',
        name: 'Stara nazwa',
        senderIds: const {'telefon-anny'},
        lastReportAt: _day(13),
        workouts: [
          _done('A', 7),
          _done('A', 14, comment: 'z kopii'),
        ],
        skipped: [_skipped('B', 7), _skipped('B', 14)],
      );
      final completed = first.completedWith(backup);
      expect(completed.id, 'anna');
      expect(completed.name, 'Anna Nowak');
      expect(completed.lastReportAt, first.lastReportAt);
      expect(_weeks(completed), ['14: A B, bez C', '7: A, bez B']);
      expect(completed.weeks.first.done.first.comment, isEmpty);
    });
  });

  group('kto przysłał wyniki', () {
    final anna = Client.from(_report([_done('A', 14)]), id: 'anna');

    ReportImport match(ClientReport report, [List<Client>? clients]) =>
        ReportImport.of(report, clients: clients ?? [anna], newId: 'nowy');

    test('poznaje osobę po aplikacji, nawet z innym podpisem', () {
      final import = match(_report([_done('B', 16)], name: 'A. Nowak'));
      expect(import.known, anna);
      expect(import.isKnown, isFalse);
      expect(import.resultFor(import.known).id, 'anna');
      expect(match(_report([_done('A', 14)])).isKnown, isTrue);
    });

    test('dopisany komentarz, powód albo masa ciała to też nowość', () {
      final before = _report(
        [workoutFrom(_plan, 'A', _day(14))],
        skipped: [_skipped('B', 14)],
      );
      final client = Client.from(before, id: 'anna');
      expect(match(before, [client]).isKnown, isTrue);
      for (final changed in [
        _report(
          [workoutFrom(_plan, 'A', _day(14), comment: 'Ciężko')],
          skipped: [_skipped('B', 14)],
          sentOn: 21,
        ),
        _report([_done('A', 14)], skipped: [_skipped('B', 14)], sentOn: 21),
        _report(
          [workoutFrom(_plan, 'A', _day(14))],
          skipped: [_skipped('B', 14, SkipCause.illness)],
          sentOn: 21,
        ),
      ]) {
        final import = match(changed, [client]);
        expect(import.isKnown, isFalse);
        expect(client.countNewIn(changed.workouts), 0);
      }
    });

    test('nowa osoba', () {
      final import = match(
        _report([_done('A', 14)], sender: 'inny', name: 'Piotr'),
      );
      expect(import.known, isNull);
      expect(import.namesakes, isEmpty);
      expect(import.resultFor(null).id, 'nowy');
    });

    test('ta sama nazwa z innego telefonu wymaga decyzji trenera', () {
      final import = match(
        _report([_done('B', 16)], sender: 'nowy-telefon', name: 'anna  nowak'),
      );
      expect(import.known, isNull);
      expect(import.namesakes, [anna]);
      expect(import.resultFor(anna).workouts, hasLength(2));
      expect(import.resultFor(null).workouts, hasLength(1));
    });
  });
}
