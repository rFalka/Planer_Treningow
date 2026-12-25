import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/heart_rate_overlay.dart';
import 'package:planer_treningow/domain/recording/recording.dart';
import 'package:planer_treningow/domain/recording/recording_analysis.dart';
import 'package:planer_treningow/domain/recording/workout_split.dart';
import 'package:planer_treningow/domain/time_range.dart';

import '../../recordings.dart';

/// Trening, w którym zmierzono tylko tętno [beats].
RecordingAnalysis _workout(List<double> beats, List<TimeRange> work) =>
    RecordingAnalysis(
      recording: Recording(
        activity: Activity.running,
        start: DateTime.utc(2026, 6, 1, 16),
        channels: {Channel.heartRate: beats},
      ),
      split: WorkoutSplit(work),
    );

/// Dwa interwały po 60 s z minutą przerwy po każdym, po rozgrzewce [warmUp]
/// sekund. Tętno jest stałe: [work] w wysiłku i [rest] w przerwie.
RecordingAnalysis _pair({
  int warmUp = 0,
  (double, double) work = (160, 170),
  double rest = 120,
  int lastRest = 60,
}) => _workout(
  [
    ...List.filled(warmUp, 100),
    ...List.filled(60, work.$1),
    ...List.filled(60, rest),
    ...List.filled(60, work.$2),
    ...List.filled(lastRest, rest),
  ],
  [rangeOf(warmUp, warmUp + 60), rangeOf(warmUp + 120, warmUp + 180)],
);

void main() {
  test('jest dopiero z dwóch treningów z tętnem', () {
    final unmeasured = RecordingAnalysis(
      recording: recordingOf(const [(300, 0.6)], channels: {Channel.speed}),
      split: WorkoutSplit(const []),
    );
    expect(HeartRateOverlay.of([_pair()]), isEmpty);
    expect(HeartRateOverlay.of([_pair(), unmeasured]), isEmpty);
    final [whole, average] = HeartRateOverlay.of([
      _pair(),
      unmeasured,
      _pair(),
    ]);
    expect(whole, isA<WholeWorkouts>());
    expect(average, isA<AverageIntervals>());
    // Trening bez tętna nie zostawia pustej linii.
    expect(whole.workouts, hasLength(2));
    expect(whole.beats, hasLength(2));
  });

  group('całe treningi', () {
    test('pierwsze interwały zaczynają się razem', () {
      final overlay = WholeWorkouts([
        _pair(warmUp: 30),
        _pair(warmUp: 90),
        _pair(warmUp: 60),
      ]);
      expect(
        [for (final beats in overlay.beats) beats.indexOf(160)],
        [90, 90, 90],
      );
      expect(overlay.beatsAt(0, const Duration(seconds: 59)), isNull);
      expect(overlay.beatsAt(0, const Duration(seconds: 60)), 100);
      expect(overlay.beatsAt(0, const Duration(hours: 1)), isNull);
      // Odcinki ostatniego, który ma o 30 s krótszą rozgrzewkę od środkowego.
      expect(overlay.split.work, [rangeOf(90, 150), rangeOf(210, 270)]);
      expect(overlay.whole, rangeOf(0, 330));
    });

    test('liczy się początek pierwszego interwału, a nie ostatniego', () {
      final overlay = WholeWorkouts([
        _workout(List.filled(180, 150), [rangeOf(0, 60), rangeOf(120, 180)]),
        _workout(List.filled(400, 160), [rangeOf(30, 90), rangeOf(200, 390)]),
      ]);
      expect(overlay.beatsAt(0, const Duration(seconds: 29)), isNull);
      expect(overlay.beatsAt(0, const Duration(seconds: 30)), 150);
      // Odcinki ostatniego nie kończą się tam, gdzie krótszy zapis.
      expect(overlay.split.work, [rangeOf(30, 90), rangeOf(200, 390)]);
      expect(overlay.whole, rangeOf(0, 400));
    });

    test('bez interwałów zaczynają się od startu', () {
      final overlay = WholeWorkouts([
        _workout(List.filled(600, 140), [rangeOf(100, 600)]),
        _workout(List.filled(900, 150), [rangeOf(200, 900)]),
      ]);
      expect(overlay.beatsAt(1, Duration.zero), 150);
      expect(overlay.whole, rangeOf(0, 900));
      expect(overlay.note, contains('zaczynają się razem'));
      // Z jednego ciągłego wysiłku nie ma czego uśredniać.
      expect(HeartRateOverlay.of(overlay.workouts), hasLength(1));
      // Wystarczy jeden taki trening, żeby nie było czego wyrównać.
      final mixed = WholeWorkouts([
        _pair(warmUp: 30),
        _workout(List.filled(600, 140), const []),
      ]);
      expect(mixed.beatsAt(0, Duration.zero), 100);
      expect(mixed.beatsAt(1, Duration.zero), 140);
    });
  });

  group('średni interwał', () {
    double? beatsAt(HeartRateOverlay overlay, int second, {int index = 0}) =>
        overlay.beatsAt(index, Duration(seconds: second));

    test('to średnia ze wszystkich, razem z przerwą', () {
      final overlay = AverageIntervals([
        _pair(warmUp: 30),
        _pair(work: (150, 154)),
      ]);
      expect(overlay.whole, rangeOf(0, 120));
      expect(overlay.split.work, [rangeOf(0, 60)]);
      expect(beatsAt(overlay, 0), 165);
      expect(beatsAt(overlay, 59), 165);
      expect(beatsAt(overlay, 60), 120);
      expect(beatsAt(overlay, 119), 120);
      expect(beatsAt(overlay, 0, index: 1), 152);
    });

    test('ostatni bez przerwy w zapisie odpada', () {
      // Po ostatnim zegarek wyłączono po 20 s. Gdyby liczył się tylko do
      // połowy, linia skoczyłaby tam, gdzie go zabrakło.
      final overlay = AverageIntervals([_pair(lastRest: 20), _pair()]);
      expect(beatsAt(overlay, 0), 160);
      expect(beatsAt(overlay, 0, index: 1), 165);
    });

    test('spadek zaczyna się razem mimo różnej długości interwałów', () {
      // Interwały po 60 i 80 s, a w drugim treningu po 70 s.
      final uneven = _workout(
        [
          ...List.filled(60, 160),
          ...List.filled(60, 120),
          ...List.filled(80, 160),
          ...List.filled(60, 120),
        ],
        [rangeOf(0, 60), rangeOf(120, 200)],
      );
      final longer = _workout(
        [
          for (var index = 0; index < 2; index++) ...[
            ...List.filled(70, 150),
            ...List.filled(50, 110),
          ],
        ],
        [rangeOf(0, 70), rangeOf(120, 190)],
      );
      final overlay = AverageIntervals([uneven, longer]);
      expect(overlay.split.work, [rangeOf(0, 60)]);
      expect(overlay.whole, rangeOf(0, 120));
      for (final (index, work, rest) in const [(0, 160, 120), (1, 150, 110)]) {
        expect(beatsAt(overlay, 59, index: index), work);
        expect(beatsAt(overlay, 60, index: index), rest);
      }
      // Drugi ma o 10 s krótszą przerwę.
      expect(beatsAt(overlay, 109, index: 1), 110);
      expect(beatsAt(overlay, 110, index: 1), isNull);
    });

    test('pomija sekundy bez pomiaru', () {
      final whole = _pair();
      final beats = whole.recording.valuesOf(Channel.heartRate);
      final overlay = AverageIntervals([
        _workout([
          for (final (second, value) in beats.indexed)
            second == 5 || second == 6 || second == 126
                ? Recording.missing
                : value,
        ], whole.split.work),
        whole,
      ]);
      expect(beatsAt(overlay, 4), 165);
      // Jeden z dwóch interwałów ma w tej sekundzie pomiar, a potem żaden.
      expect(beatsAt(overlay, 5), 170);
      expect(beatsAt(overlay, 6), isNull);
    });

    test('nie ma go dla interwałów różnej długości', () {
      final analysis = RecordingAnalysis(
        recording: pyramid(),
        split: WorkoutSplit(pyramidWork),
      );
      expect(AverageIntervals.fits(analysis), isFalse);
      expect(AverageIntervals.fits(_pair()), isTrue);
      // Minuta więcej w jednym z czterominutowych jeszcze nie przeszkadza.
      bool fits(int longest) => AverageIntervals.fits(
        _workout(List.filled(1200, 150), [
          rangeOf(0, longest),
          rangeOf(600, 840),
        ]),
      );
      expect(fits(300), isTrue);
      expect(fits(360), isTrue);
      expect(fits(361), isFalse);
      expect(HeartRateOverlay.of([analysis, analysis]), hasLength(1));
      // Wystarczy jeden taki trening w serii.
      expect(HeartRateOverlay.of([_pair(), analysis]), hasLength(1));
    });
  });

  test('chwilę opisuje od startu albo od początku interwału', () {
    const moment = Duration(seconds: 75);
    String clock(Duration time) => '${time.inSeconds} s';
    final [whole, average] = HeartRateOverlay.of([_pair(), _pair()]);
    expect(whole.describe(moment, clock), '75 s');
    expect(average.describe(moment, clock), '75 s od początku interwału');
  });
}
