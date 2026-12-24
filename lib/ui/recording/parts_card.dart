import 'package:material_ui/material_ui.dart';

import '../../domain/endurance_protocol.dart';
import '../../domain/language.dart';
import '../../domain/recording/channel.dart';
import '../../domain/recording/recording_analysis.dart';
import '../../domain/recording/workout_split.dart';
import '../../domain/time_range.dart';
import '../formatting.dart';
import '../widgets/interval_heart_rate_cards.dart';
import '../widgets/section_card.dart';

/// Rozgrzewka, wysiłek, przerwy i rozchodzenie obok siebie: ile trwały, przy
/// jakim tętnie i pracy.
class PartsCard extends StatelessWidget {
  PartsCard(this.analysis, {super.key, required this.onSelected});

  final RecordingAnalysis analysis;

  /// Dostaje fragment zapisu z dotkniętego wiersza.
  final ValueChanged<TimeRange> onSelected;

  late final List<WorkoutPart> _parts = analysis.split.partsIn(
    analysis.recording,
  );

  /// Czy jest co pokazać: sam wysiłek to już wskaźniki całego treningu.
  bool get isUseful => _parts.length > 1;

  /// Nazwa części w tabeli i w porównaniu.
  static String nameOf(StepRole role, {required bool isSingle}) =>
      switch (role) {
        StepRole.work when !isSingle => tr('Interwały', 'Intervals'),
        StepRole.recovery => tr('Przerwy', 'Recoveries'),
        _ => role.label,
      };

  static Duration _timeOf(Iterable<TimeRange> ranges) =>
      ranges.fold(Duration.zero, (sum, range) => sum + range.length);

  /// Ile zapisu nie należy do żadnej części, np. droga na siłownię.
  Duration get _outside =>
      analysis.recording.length -
      _parts.fold(Duration.zero, (sum, part) => sum + _timeOf(part.ranges));

  @override
  Widget build(BuildContext context) {
    final recording = analysis.recording;
    final work = recording.mainWork;
    final hasBeats = recording.has(Channel.heartRate);
    final clocks = formatClocks(_parts.map((part) => _timeOf(part.ranges)));
    List<String> rowOf(WorkoutPart part, String clock) {
      final (:role, :ranges) = part;
      final highest = [
        for (final range in ranges)
          ?recording.rangeOf(Channel.heartRate, range)?.highest,
      ];
      final beats = recording.averageAcross(Channel.heartRate, ranges);
      final output = work == null || recording.isIdle(work, ranges)
          ? null
          : recording.averageAcross(work, ranges);
      return [
        nameOf(role, isSingle: ranges.length == 1),
        clock,
        if (hasBeats) ...[
          beats == null ? '–' : '${beats.round()}',
          highest.isEmpty
              ? '–'
              : '${highest.reduce((a, b) => a > b ? a : b).round()}',
        ],
        if (work != null)
          output == null ? '–' : work.plain(output, recording.activity),
      ];
    }

    return SectionCard(
      title: tr('Części treningu', 'Parts of the workout'),
      note: [
        if (hasBeats)
          tr('Średnie i najwyższe tętno.', 'Average and highest heart rate.'),
        if (_outside >= const Duration(seconds: 30))
          tr(
            'Poza schematem zostało ${formatClock(_outside)} zapisu.',
            '${formatClock(_outside)} of the recording is outside the scheme.',
          ),
      ].join(' '),
      children: [
        IntervalTable(
          isNumberWide: true,
          header: [
            '',
            tr('Czas', 'Time'),
            if (hasBeats) ...[tr('Śr.', 'Avg'), tr('Maks.', 'Max')],
            if (work != null) work.headerIn(recording.activity),
          ],
          rows: [
            for (final (index, part) in _parts.indexed)
              rowOf(part, clocks[index]),
          ],
          onSelected: (index) => onSelected((
            from: _parts[index].ranges.first.from,
            to: _parts[index].ranges.last.to,
          )),
        ),
      ],
    );
  }
}
