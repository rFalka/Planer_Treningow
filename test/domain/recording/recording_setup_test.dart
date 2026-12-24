import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/endurance_protocol.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/protocol_notation.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/recording_setup.dart';
import 'package:planer_treningow/domain/time_range.dart';

import '../../recordings.dart';

EnduranceProtocol _protocol(String text) =>
    EnduranceProtocol(main: parseProtocolParts(text, isMain: true));

void main() {
  final recording = recordingOf([
    (430, 0.5),
    ...intervalsOf(4, 240, rest: 180),
    (300, 0.4),
  ]);
  final setup = RecordingSetup(recording);

  test('zaczyna od wykrytych interwałów', () {
    expect(setup.method, SplitMethod.found);
    expect(setup.split.work, hasLength(4));
    expect(setup.recording, recording);
    expect(setup.isTrimmed, isFalse);
  });

  test('bez interwałów bierze najmocniejszy ciągły wysiłek', () {
    final steady = RecordingSetup(
      recordingOf(const [(900, 0.5), (1200, 0.85), (600, 0.4)]),
    );
    expect(steady.split.hasIntervals, isFalse);
    expect(steady.split.work.single.length.inMinutes, closeTo(20, 1));
    expect(steady.withoutSplit().split.work, isEmpty);
  });

  group('przycięcie', () {
    test('zostawia fragment i szuka w nim od nowa', () {
      final trimmed = setup.trimmedTo(rangeOf(400, 1600));
      expect(trimmed.recording.seconds, 1200);
      expect(trimmed.isTrimmed, isTrue);
      expect(trimmed.split.work, hasLength(3));
    });

    test('kolejne liczy się od tego, co zostało', () {
      final twice = setup
          .trimmedTo(rangeOf(400, 1400))
          .trimmedTo(rangeOf(100, 500));
      expect(twice.recording.seconds, 400);
      expect(
        twice.recording.start,
        recording.start.add(const Duration(seconds: 500)),
      );
    });

    test('da się cofnąć, razem z ręcznie poprawionymi interwałami', () {
      final custom = setup
          .trimmedTo(rangeOf(400, 1400))
          .withInterval(rangeOf(700, 760));
      final before = secondsOf(custom.split.work);
      final whole = custom.untrimmed();
      expect(whole.recording, recording);
      expect(secondsOf(whole.split.work), [
        for (final (from, to) in before) (from + 400, to + 400),
      ]);
    });

    test('do kilku sekund to pomyłka', () {
      expect(
        () => setup.trimmedTo(rangeOf(400, 410)),
        throwsA(isA<ValidationException>()),
      );
    });

    test('protokół zostaje z tyloma odcinkami, ile się mieści', () {
      final fitted = setup.placing(_protocol('4 × 4 min, 3 min'));
      final trimmed = fitted.trimmedTo(rangeOf(400, 1120));
      expect(trimmed.method, SplitMethod.protocol);
      expect(trimmed.split.work, hasLength(2));
      // Z niecałego odcinka nic nie wynika, więc wraca wykrywanie.
      final rest = fitted.trimmedTo(rangeOf(400, 600));
      expect(rest.method, SplitMethod.found);
    });
  });

  group('protokół', () {
    final fitted = setup.placing(_protocol('4 × 4 min, 3 min'));

    test('daje swoje odcinki', () {
      expect(fitted.split.work, hasLength(4));
      expect(fitted.split.protocol, isNotNull);
      expect(fitted.placed!.clarity, greaterThan(0.5));
    });

    test('da się przesunąć', () {
      final moved = fitted
          .shiftedBy(const Duration(seconds: 5))
          .shiftedBy(const Duration(seconds: 5));
      expect(
        moved.split.work.first.from - fitted.split.work.first.from,
        const Duration(seconds: 10),
      );
    });

    test('nowe dopasowanie zaczyna bez przesunięcia', () {
      final again = fitted
          .shiftedBy(const Duration(seconds: 30))
          .placing(_protocol('4 × 4 min, 3 min'));
      expect(again.shift, Duration.zero);
    });

    test('za długi rzuca błąd od razu', () {
      expect(
        () => setup.placing(_protocol('2 × 60 min, 3 min')),
        throwsA(isA<ValidationException>()),
      );
    });

    test('z rozgrzewką i rozchodzeniem dzieli cały trening', () {
      final scheme = setup.placing(
        parseProtocol('4 × 4 min, 3 min', warmUp: '7 min', coolDown: '5 min'),
      );
      expect(
        [for (final part in scheme.split.partsIn(recording)) part.role],
        [StepRole.warmUp, StepRole.work, StepRole.recovery, StepRole.coolDown],
      );
      final moved = scheme.shiftedBy(const Duration(seconds: 5));
      expect(
        moved.split.warmUp!.to - scheme.split.warmUp!.to,
        const Duration(seconds: 5),
      );
    });

    test('może trzymać się dokładnie czasów, także w drugim pliku', () {
      final exact = setup.placing(
        _protocol('4 × 230 s, 190 s'),
        followsChart: false,
      );
      for (final work in exact.split.work) {
        expect(work.length, const Duration(seconds: 230));
      }
      final other = exact.appliedTo(recording);
      expect(other.followsChart, isFalse);
      expect(other.split.work, exact.split.work);
      expect(exact.placing(_protocol('4 × 4 min')).followsChart, isFalse);
    });

    test('zostaje w pamięci po przejściu na wykrywanie', () {
      expect(fitted.searching().protocol, fitted.protocol);
    });
  });

  group('ręczne poprawki', () {
    test('usuwają i dodają odcinki', () {
      final custom = setup.withoutInterval(0).withInterval(rangeOf(60, 120));
      expect(custom.method, SplitMethod.custom);
      expect(custom.split.work, hasLength(4));
      expect(secondsOf(custom.split.work).first, (60, 120));
    });

    test('znikają po wykryciu od nowa', () {
      expect(setup.withoutInterval(0).searching().split.work, setup.split.work);
    });
  });

  group('poprawki pomiarów', () {
    test('skoki tętna zostają, dopóki nikt ich nie usunie', () {
      final beats = [...recording.valuesOf(Channel.heartRate)];
      for (var second = 1000; second < 1005; second++) {
        beats[second] = 230;
      }
      final spiky = RecordingSetup(
        recording.withChannel(Channel.heartRate, beats),
      );
      double highest(RecordingSetup setup) => setup.recording
          .rangeOf(Channel.heartRate, setup.recording.whole)!
          .highest;
      expect(spiky.spikes!.count, 1);
      expect(highest(spiky), 230);
      final cleaned = spiky.withSpikes(isKept: false);
      expect(highest(cleaned), lessThan(195));
      expect(cleaned.spikes!.count, 1, reason: 'żeby dało się cofnąć');
      expect(highest(cleaned.withSpikes(isKept: true)), 230);
    });

    test('podwójne kroki są poprawione, a oryginał da się przywrócić', () {
      List<double> steps(double count) => List.filled(recording.seconds, count);
      final watch = recording.withChannel(Channel.cadence, steps(180));
      final setup = RecordingSetup(
        watch.withCorrected(Channel.cadence, steps(90)),
      );
      double cadence(RecordingSetup setup) =>
          setup.recording.average(Channel.cadence)!;
      expect(setup.hasDoubledSteps, isTrue);
      expect(cadence(setup), 90);
      final original = setup.withDoubledSteps(isKept: true);
      expect(cadence(original), 180);
      expect(original.hasDoubledSteps, isTrue);
      expect(cadence(original.withDoubledSteps(isKept: false)), 90);
      expect(RecordingSetup(recording).hasDoubledSteps, isFalse);
    });
  });

  group('drugi plik potraktowany tak samo', () {
    final other = recordingOf([
      (300, 0.5),
      ...intervalsOf(4, 240, rest: 180),
      (200, 0.4),
    ]);

    test('dostaje ten sam protokół', () {
      final next = setup
          .placing(_protocol('4 × 4 min, 3 min'))
          .appliedTo(other);
      expect(next.method, SplitMethod.protocol);
      expect(next.split.work.first.from.inSeconds, closeTo(300, 5));
    });

    test('gdy nie mieści się ani jeden odcinek, szuka interwałów', () {
      final next = setup
          .placing(_protocol('4 × 4 min, 3 min'))
          .appliedTo(recordingOf(const [(200, 0.5)]));
      expect(next.method, SplitMethod.found);
    });

    test('zostaje bez podziału albo z tym samym kanałem', () {
      expect(setup.withoutSplit().appliedTo(other).method, SplitMethod.whole);
      expect(
        setup.searching(by: Channel.speed).appliedTo(other).searched,
        Channel.speed,
      );
      expect(
        setup.withoutInterval(0).appliedTo(other).split.work,
        hasLength(4),
        reason: 'ręczne poprawki dotyczyły pierwszego pliku',
      );
    });

    test('ma skoki tętna usunięte tak jak pierwszy', () {
      expect(
        setup.withSpikes(isKept: false).appliedTo(other).keepsSpikes,
        isFalse,
      );
    });
  });

  group('podział jest taki sam', () {
    RecordingSetup intervals(int count, int seconds) => RecordingSetup(
      recordingOf([
        (400, 0.4),
        ...intervalsOf(count, seconds, rest: 180),
        (400, 0.3),
      ]),
    );
    final steady = RecordingSetup(recordingOf([(2400, 0.6)]));

    test('przy tylu samych i podobnie długich interwałach', () {
      final base = intervals(4, 240);
      expect(intervals(4, 250).isSplitLike(base), isTrue);
      expect(intervals(5, 240).isSplitLike(base), isFalse);
      expect(intervals(4, 120).isSplitLike(base), isFalse);
      expect(steady.isSplitLike(base), isFalse);
      expect(base.isSplitLike(steady), isFalse);
      expect(steady.isSplitLike(steady), isTrue);
    });

    test('gdy schemat naprawdę pasuje do zapisu', () {
      final protocol = parseProtocol('4 × 4 min, przerwa 3 min');
      final base = intervals(4, 240).placing(protocol);
      expect(intervals(4, 240).placing(protocol).isSplitLike(base), isTrue);
      // Na równym biegu schemat da się położyć, ale nic tam nie znaczy.
      expect(steady.placing(protocol).isSplitLike(base), isFalse);
      expect(intervals(4, 240).isSplitLike(base), isFalse);
    });
  });

  test('szukać można tylko w tym, co zmierzył zegarek', () {
    expect(setup.searchable, [Channel.speed, Channel.heartRate]);
    final stairs = RecordingSetup(
      recordingOf(
        const [(600, 0.6)],
        activity: Activity.stairs,
        channels: const {Channel.heartRate, Channel.cadence},
      ),
    );
    expect(stairs.searchable, [Channel.cadence, Channel.heartRate]);
  });
}
