import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../../domain/recording/channel.dart';
import '../../domain/recording/movement_technique.dart';
import '../../domain/recording/recording_analysis.dart';
import '../../domain/time_range.dart';
import '../widgets/comparison_table.dart';
import '../widgets/heart_rate_metrics.dart';
import 'comparison_numbers.dart';

// Wskaźniki pracy z pliku zegarka: technika biegu i moc. Są tylko te, które
// zegarek mierzył.

/// Technika biegu: średnio oraz na początku i pod koniec, gdy narasta
/// zmęczenie.
List<Metric> techniqueMetrics(RecordingAnalysis analysis) {
  final technique = analysis.technique;
  if (technique == null) return const [];
  final activity = analysis.recording.activity;
  return [
    for (final trait in technique.traits)
      (
        label:
            '${trait.channel.labelIn(activity)} '
            '(${trait.channel.unitIn(activity)})',
        value: trait.channel.plain(trait.average, activity),
        detail: _describe(trait, technique, analysis),
      ),
  ];
}

String _describe(
  TechniqueTrait trait,
  MovementTechnique technique,
  RecordingAnalysis analysis,
) {
  final activity = analysis.recording.activity;
  final start = trait.channel.plain(trait.start, activity);
  final end = trait.channel.plain(trait.end, activity);
  return technique.isAcrossIntervals
      ? tr(
          'w 1. interwale $start, w ostatnim $end',
          '$start in interval 1, $end in the last one',
        )
      : tr(
          'w pierwszej ćwiartce $start, w ostatniej $end',
          '$start in the first quarter, $end in the last one',
        );
}

/// Moc z całego treningu.
List<Metric> powerMetrics(RecordingAnalysis analysis) {
  final power = analysis.power;
  if (power == null) return const [];
  return [
    (
      label: tr('Średnia moc', 'Average power'),
      value: '${power.average.round()} W',
      detail: tr(
        'razem z zerami, bez pauz; praca ${power.kilojoules.round()}\u00A0kJ',
        'zeros included, pauses not; work ${power.kilojoules.round()}\u00A0kJ',
      ),
    ),
    if ((power.normalized, power.variability) case (
      final normalized?,
      final variability?,
    ))
      (
        label: tr('Moc znormalizowana', 'Normalized power'),
        value: '${normalized.round()} W',
        detail: tr(
          'równa moc, która zmęczyłaby tak samo; zmienność '
              '${formatDecimals(variability, 2)}',
          'a steady power that would tire as much; variability '
              '${formatDecimals(variability, 2)}',
        ),
      ),
  ];
}

/// Praca i oddechy w pierwszym i ostatnim z takich samych interwałów, obok
/// ich tętna.
List<ComparedNumber> responseNumbers(RecordingAnalysis analysis) {
  final comparable = analysis.heartRate?.comparable ?? const [];
  if (comparable.isEmpty) return const [];
  final recording = analysis.recording;
  final activity = recording.activity;
  final (first, last) = (comparable.first.range, comparable.last.range);
  ComparedNumber? row(
    String label,
    Channel channel,
    TimeRange before,
    TimeRange after,
  ) => switch ((
    recording.average(channel, before),
    recording.average(channel, after),
  )) {
    (final from?, final to?) => (
      label: label,
      before: channel.plain(from, activity),
      after: channel.plain(to, activity),
      change: formatWorkChange(channel, activity, from, to),
    ),
    _ => null,
  };
  return [
    if (recording.mainWork case final work?)
      row(
        '${work.labelIn(activity)} (${work.unitIn(activity)})',
        work,
        first,
        last,
      ),
    row(
      tr('Oddechy pod koniec', 'Breaths at the end'),
      Channel.breathing,
      first.ending,
      last.ending,
    ),
  ].nonNulls.toList();
}
