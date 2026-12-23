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
  });

  test('bez interwałów bierze najmocniejszy ciągły wysiłek', () {
    final steady = RecordingSetup(
      recordingOf(const [(900, 0.5), (1200, 0.85), (600, 0.4)]),
    );
    expect(steady.split.hasIntervals, isFalse);
    expect(steady.split.work.single.length.inMinutes, closeTo(20, 1));
    expect(steady.withoutSplit().split.work, isEmpty);
  });

  group('protokół', () {
    final fitted = setup.fittedTo(_protocol('4 × 4 min, 3 min'));

    test('daje swoje odcinki', () {
      expect(fitted.split.work, hasLength(4));
      expect(fitted.split.protocol, isNotNull);
      expect(fitted.fitted!.clarity, greaterThan(0.5));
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
          .fittedTo(_protocol('4 × 4 min, 3 min'));
      expect(again.shift, Duration.zero);
    });

    test('za długi rzuca błąd od razu', () {
      expect(
        () => setup.fittedTo(_protocol('10 × 10 min, 3 min')),
        throwsA(isA<ValidationException>()),
      );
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
