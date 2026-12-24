import '../../domain/endurance_equipment.dart';
import '../../domain/endurance_protocol.dart';
import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../../domain/recording/activity.dart';
import '../../domain/recording/channel.dart';
import '../../domain/recording/recording_analysis.dart';
import '../../domain/recording/recording_comparison.dart';
import '../formatting.dart';
import '../widgets/comparison_table.dart';
import '../widgets/heart_rate_columns.dart';
import 'efficiency_card.dart';
import 'parts_card.dart';

/// Jak liczyć jedną wielkość i jak zapisać ją oraz różnicę.
typedef _Quantity = ({
  String label,
  double? Function(RecordingAnalysis analysis) value,
  String Function(double value) format,
  String Function(double before, double after) change,
});

/// Liczby z całych treningów. Są tylko te, które da się policzyć w obu.
List<ComparedNumber> wholeNumbers(RecordingComparison comparison) {
  final activity = comparison.after.recording.activity;
  return _numbersOf(comparison, [
    _quantity(
      tr('Czas', 'Time'),
      (analysis) => analysis.recording.length.inSeconds.toDouble(),
      _formatSeconds,
    ),
    if (comparison.isSameKind) ...[
      _quantity(
        tr('Dystans', 'Distance'),
        (analysis) => switch (analysis.recording.metersIn()) {
          final meters? => shownDistance(meters),
          null => null,
        },
        formatDistance,
      ),
      _work(
        Channel.speed,
        activity,
        (analysis) => analysis.recording.average(Channel.speed),
      ),
      _work(
        Channel.power,
        activity,
        (analysis) => analysis.recording.average(Channel.power),
      ),
      _quantity(
        tr('Moc znormalizowana', 'Normalized power'),
        (analysis) => analysis.power?.normalized?.roundToDouble(),
        (value) => '${value.round()} W',
      ),
      _quantity(
        tr('W górę', 'Climb'),
        (analysis) =>
            (analysis.elevation?.total.up ??
                    analysis.climbedIn(analysis.recording.whole))
                ?.roundToDouble(),
        (value) => '${value.round()} m',
      ),
    ],
    _whole(
      tr('Średnie tętno', 'Average heart rate'),
      (analysis) => analysis.heartRate?.average,
    ),
    _whole(
      tr('Najwyższe tętno', 'Highest heart rate'),
      (analysis) => analysis.heartRate?.highest.toDouble(),
    ),
    _quantity(
      tr('Powyżej 90% maks.', 'Above 90% of max'),
      (analysis) => analysis.heartRate?.timeNearMax?.inSeconds.toDouble(),
      _formatSeconds,
    ),
    _whole('TRIMP', (analysis) => analysis.heartRate?.trimp),
  ]);
}

/// Liczby z samego wysiłku, bez rozgrzewki i przerw.
///
/// Gdy wysiłkiem jest cały trening, średnie są już w [wholeNumbers] i tutaj
/// ich nie ma.
List<ComparedNumber> workNumbers(RecordingComparison comparison) {
  final RecordingComparison(:before, :after) = comparison;
  final hasSplit = before.split.work.isNotEmpty || after.split.work.isNotEmpty;
  final activity = after.recording.activity;
  final channel = after.efficiency?.channel;
  final isSameWork =
      comparison.isSameKind && channel == before.efficiency?.channel;
  final dropTime = after.heartRate?.dropTime;
  return _numbersOf(comparison, [
    if (hasSplit) ...[
      if (isSameWork && channel != null)
        _work(channel, activity, (analysis) => analysis.efficiency?.output),
      _whole(
        tr('Średnie tętno', 'Average heart rate'),
        (analysis) => analysis.heartRate?.workAverage,
      ),
    ],
    if (isSameWork) ...[
      (
        label: tr('Na uderzenie serca', 'Per heartbeat'),
        value: (analysis) => analysis.efficiency?.perBeat.value,
        format: (value) => after.efficiency!.perBeat.withValue(value).label,
        change: (from, to) => formatChange((to / from - 1) * 100),
      ),
      // Zmiany między interwałami nie porównuje się ze zmianą między połowami.
      if ((after.efficiency?.change?.intervals == null) ==
          (before.efficiency?.change?.intervals == null))
        (
          label: tr('Zmiana w trakcie', 'Change during the workout'),
          value: (analysis) => analysis.efficiency?.change?.percent,
          format: formatChange,
          change: formatPoints,
        ),
    ],
    if (dropTime != null && dropTime == before.heartRate?.dropTime)
      (
        label: tr(
          'Spadek po ${noBreak('${dropTime.inSeconds} s')}',
          'Drop after ${noBreak('${dropTime.inSeconds} s')}',
        ),
        value: (analysis) => analysis.heartRate?.averageDrop?.roundToDouble(),
        format: formatDrop,
        change: (from, to) => formatDrop(to - from),
      ),
  ]);
}

String get warmUpEndLabel => tr('Koniec rozgrzewki', 'End of the warm-up');

/// Tętno w tych częściach treningu, które mają oba.
List<ComparedNumber> partNumbers(
  RecordingComparison comparison,
) => _numbersOf(comparison, [
  for (final role in StepRole.values) ...[
    _whole(
      PartsCard.nameOf(role, isSingle: !comparison.after.split.hasIntervals),
      (analysis) => analysis.beatsIn(role),
    ),
    if (role == StepRole.warmUp)
      _whole(
        warmUpEndLabel,
        (analysis) => switch (analysis.warmUpEnd) {
          final range? => analysis.recording.average(Channel.heartRate, range),
          null => null,
        },
      ),
  ],
]);

/// Interwały po kolei, każdy z odpowiadającym mu z drugiego treningu.
/// [channel] to tętno albo praca.
List<ComparedNumber> intervalNumbers(
  RecordingComparison comparison,
  Channel channel,
) {
  final activity = comparison.after.recording.activity;
  return [
    for (var index = 0; index < comparison.commonIntervals; index++)
      ..._numbersOf(comparison, [
        channel == Channel.heartRate
            ? _whole(
                '${index + 1}',
                (analysis) => analysis.recording.average(
                  channel,
                  analysis.split.work[index],
                ),
              )
            : _work(
                channel,
                activity,
                label: '${index + 1}',
                (analysis) => analysis.recording.average(
                  channel,
                  analysis.split.work[index],
                ),
              ),
      ]),
  ];
}

/// Najważniejszy wniosek jednym zdaniem; `null`, gdy brakuje do niego danych.
String? describeComparison(RecordingComparison comparison) {
  if (!comparison.isSameKind) return null;
  final (before, after) = (
    comparison.before.efficiency,
    comparison.after.efficiency,
  );
  if (before == null || after == null || before.channel != after.channel) {
    return null;
  }
  final workChange = (after.output / before.output - 1) * 100;
  final work = formatChange(workChange.abs()).replaceFirst('+', '');
  final (beats, expected) = (
    comparison.after.effortBeats,
    comparison.before.beatsAt(after.output),
  );
  if (beats == null || expected == null) {
    return tr(
      'Praca różniła się o $work, więc z tętna nie widać jeszcze, która forma '
          'była lepsza.',
      'The work differed by $work, so the heart rate cannot tell yet which '
          'day was better.',
    );
  }
  final size = (beats - expected).abs().round();
  if (size < beats * _dayToDay) {
    return tr(
      'Wydajność podobna. Przy tej samej pracy tętno różniło się o $size, '
          'czyli tyle, ile zwykłe wahania z dnia na dzień.',
      'Similar efficiency. For the same work the heart rate differed by '
          '$size, which is within the usual day-to-day variation.',
    );
  }
  final isLower = beats < expected;
  if (workChange.abs() <= _sameWork) {
    return isLower
        ? tr(
            'Przy tej samej pracy tętno było niższe o $size.',
            'For the same work the heart rate was $size lower.',
          )
        : tr(
            'Przy tej samej pracy tętno było wyższe o $size.',
            'For the same work the heart rate was $size higher.',
          );
  }
  final difference = workChange > 0
      ? tr('Praca była większa o $work.', 'There was $work more work.')
      : tr('Praca była mniejsza o $work.', 'There was $work less work.');
  return isLower
      ? tr(
          'W przeliczeniu na tę samą pracę tętno było niższe o ok. $size. '
              '$difference',
          'Converted to the same work the heart rate was about $size lower. '
              '$difference',
        )
      : tr(
          'W przeliczeniu na tę samą pracę tętno było wyższe o ok. $size. '
              '$difference',
          'Converted to the same work the heart rate was about $size higher. '
              '$difference',
        );
}

/// O taką część tętno zmienia się z dnia na dzień przy tym samym wysiłku.
const _dayToDay = 0.03;

/// Różnica w procentach, do której praca jest jeszcze taka sama.
const _sameWork = 3;

List<ComparedNumber> _numbersOf(
  RecordingComparison comparison,
  List<_Quantity> quantities,
) => [
  for (final (:label, :value, :format, :change) in quantities)
    if ((value(comparison.before), value(comparison.after)) case (
      final before?,
      final after?,
    ))
      (
        label: label,
        before: format(before),
        after: format(after),
        change: change(before, after),
      ),
];

/// Wielkość, której różnicę zapisuje się tak samo jak ją samą, ze znakiem.
/// [value] ma już dokładność z [format], żeby różnica zgadzała się z tym, co
/// widać: 171 i 175 zawsze daje 4.
_Quantity _quantity(
  String label,
  double? Function(RecordingAnalysis analysis) value,
  String Function(double value) format,
) => (
  label: label,
  value: value,
  format: format,
  change: (before, after) => _signed(after - before, format),
);

/// Wielkość w liczbach całkowitych, np. tętno.
_Quantity _whole(
  String label,
  double? Function(RecordingAnalysis analysis) value,
) => _quantity(
  label,
  (analysis) => value(analysis)?.roundToDouble(),
  (value) => '${value.round()}',
);

/// Tempo, prędkość, moc albo kroki.
_Quantity _work(
  Channel channel,
  Activity activity,
  double? Function(RecordingAnalysis analysis) value, {
  String? label,
}) => (
  label:
      label ??
      (channel == Channel.speed
          ? channel.labelIn(activity)
          : '${channel.labelIn(activity)} (${channel.unitIn(activity)})'),
  value: value,
  format: (value) => channel.plain(value, activity),
  change: (before, after) => formatWorkChange(channel, activity, before, after),
);

/// Różnica tempa, mocy albo kroków ze znakiem, z tego, co widać.
String formatWorkChange(
  Channel channel,
  Activity activity,
  double before,
  double after,
) {
  final unit = activity.speedUnit;
  // Tempo to czas na kilometr, więc różnica też jest w sekundach.
  return channel == Channel.speed && unit.isPace
      ? _signed(
          (unit.meters / after).roundToDouble() -
              (unit.meters / before).roundToDouble(),
          formatSplit,
        )
      : _signed(
          channel.shown(after) - channel.shown(before),
          (value) => channel.plain(value, activity),
        );
}

String _formatSeconds(double seconds) =>
    formatClock(Duration(seconds: seconds.round()));

String _signed(double change, String Function(double value) format) {
  final size = format(change.abs());
  return size == format(0)
      ? size
      : change < 0
      ? '−$size'
      : '+$size';
}
