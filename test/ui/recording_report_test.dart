import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/recording.dart';
import 'package:planer_treningow/domain/recording/recording_analysis.dart';
import 'package:planer_treningow/domain/recording/recording_setup.dart';
import 'package:planer_treningow/domain/recording/workout_split.dart';
import 'package:planer_treningow/ui/recording/recording_report.dart';

import '../recordings.dart';

RecordingAnalysis _analysisOf(Recording recording) => RecordingAnalysis(
  recording: recording,
  split: RecordingSetup(recording).split,
  zones: recording.zones,
);

RecordingReport _report(
  Recording recording, {
  Set<RecordingSection>? sections,
  String comment = '',
  String author = '',
}) {
  final analysis = _analysisOf(recording);
  return RecordingReport(
    analysis,
    sections: sections ?? RecordingReport.sectionsOf(analysis).toSet(),
    comment: comment,
    author: author,
  );
}

void main() {
  final stairs = recordingOf(
    [(360, 0.4), ...intervalsOf(4, 240, rest: 180), (300, 0.2)],
    activity: Activity.stairs,
    channels: const {Channel.heartRate, Channel.cadence},
    zones: HeartRateZones.fromMax(195),
  );

  /// Wiadomość ze zwykłymi spacjami, żeby dało się ją czytelnie porównać.
  String messageOf(RecordingReport report) =>
      report.message.replaceAll('\u00A0', ' ');

  test('wiadomość ma komentarz, liczby, interwały i podpis', () {
    final report = _report(
      stairs,
      comment: ' Równe tempo do końca. ',
      author: 'Trener',
    );
    final parts = messageOf(report).split('\n\n');
    expect(parts.first, startsWith('Schody, 21.12.2026'));
    expect(parts[1], 'Równe tempo do końca.');
    expect(parts[2], startsWith('Czas: 36:00\nW górę: '));
    expect(parts[3], startsWith('Interwały (4)\n1) '));
    expect(
      parts[3],
      contains(
        RegExp(r'1\) 4:0\d · 17\d kroków/min · tętno 1\d\d \(maks\. 1\d\d\)'),
      ),
    );
    expect(parts[3].split('\n').last, startsWith('Średnio: 4:0'));
    expect(parts[4], startsWith('Tętno\nŚrednio w interwałach: '));
    expect(parts[5], startsWith('Strefy tętna\nZ5 ('));
    expect(parts.last, 'Trener');
  });

  test('wyłączone części znikają', () {
    final report = _report(stairs, sections: const {RecordingSection.chart});
    expect(report.average, isNull);
    expect(report.intervals, isEmpty);
    expect(report.metrics, isEmpty);
    expect(report.zones, isEmpty);
    expect(messageOf(report).split('\n\n'), hasLength(2));
  });

  test('do wyboru są tylko części, na które są dane', () {
    List<RecordingSection> sectionsOf(Recording recording) =>
        RecordingReport.sectionsOf(_analysisOf(recording));
    expect(sectionsOf(stairs), RecordingSection.values);
    expect(
      sectionsOf(
        recordingOf(const [(1200, 0.6)], channels: const {Channel.speed}),
      ),
      [RecordingSection.chart],
    );
    // Bez tętna maksymalnego nie ma stref.
    expect(
      sectionsOf(recordingOf(const [(1200, 0.6)])),
      isNot(contains(RecordingSection.zones)),
    );
  });

  test('średni czas to zwykła średnia, a tempo i tętno są z całej pracy', () {
    final average = RecordingReport(
      RecordingAnalysis(recording: pyramid(), split: WorkoutSplit(pyramidWork)),
      sections: const {RecordingSection.intervals},
    ).average!;
    expect(
      (average.time, average.work, average.average),
      ('2:20', '4:19', '174'),
    );
  });

  test('przy wielu interwałach zostaje sama średnia', () {
    final report = _report(
      recordingOf([
        (300, 0.4),
        ...intervalsOf(20, 30, rest: 30, easy: 0.2),
        (200, 0.3),
      ]),
    );
    expect(report.intervals, isEmpty);
    expect(report.average, isNotNull);
    final message = messageOf(report);
    expect(message, contains('Interwały (20)\nŚrednio: 0:'));
    expect(message, isNot(contains('1) ')));
  });

  test('w biegu pracą jest tempo, a podejścia są w liczbach', () {
    final report = _report(hillyRun());
    expect(report.workHeader, 'min/km');
    expect(
      [for (final fact in report.facts) fact.label],
      ['Czas', 'Dystans', 'Tempo', 'W górę', 'Śr. tętno', 'Maks. tętno'],
    );
  });

  test('nie zdradza, gdzie był trening', () {
    // Trasa z tego biegu biegnie wokół punktu 50,05 i 19,9.
    final message = _report(hillyRun()).message;
    expect(message, isNot(contains(RegExp('50[.,]0|19[.,]9'))));
  });

  test('bez daty jest sama dyscyplina', () {
    final undated = _report(
      recordingOf(const [(900, 0.6)], start: DateTime.utc(1990)),
    );
    expect(undated.date, isNull);
    expect(undated.message, startsWith('Bieg\n\n'));
  });
}
