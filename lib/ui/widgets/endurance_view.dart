import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/endurance_progress.dart';
import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../../domain/stair_machine.dart';
import '../formatting.dart';
import 'progress_views.dart';
import 'segmented_pills.dart';
import 'tile_description.dart';
import 'week_bars.dart';

/// Co pokazują słupki tygodni.
enum _WeekMetric {
  minutes,
  distance,
  climb;

  String get label => switch (this) {
    minutes => tr('Czas', 'Time'),
    distance => tr('Dystans', 'Distance'),
    climb => tr('Przewyższenie', 'Elevation'),
  };

  String describe(double value) => switch (this) {
    minutes => formatMinutes(Duration(minutes: value.round())),
    distance => formatDistance(value),
    climb => '${value.round()} m',
  };
}

/// Czas w minutach bez sekund, np. „1 h 25 min”.
String formatMinutes(Duration duration) {
  final minutes = (duration.inSeconds / 60).round();
  return noBreak(
    [
      if (minutes >= 60) '${minutes ~/ 60} h',
      if (minutes % 60 > 0 || minutes < 60) '${minutes % 60} min',
    ].join(' '),
  );
}

/// Przewyższenie, np. „320 m w górę”, a z samego poziomu „ok. 320 m w górę”.
String formatClimb(Climb climb) {
  final meters = climb.meters.round();
  return noBreak(
    climb.isEstimated
        ? tr('ok. $meters m w górę', 'about $meters m up')
        : tr('$meters m w górę', '$meters m up'),
  );
}

/// Trening wytrzymałościowy w kolejnych tygodniach i lista protokołów.
///
/// Ten sam widok ma zakładka Postępy i ekran podopiecznego.
class EnduranceView extends StatefulWidget {
  const EnduranceView({
    super.key,
    required this.history,
    required this.onOpen,
    this.machine,
  });

  final EnduranceHistory history;
  final ValueChanged<EnduranceSeries> onOpen;

  /// Schody z ustawień, dla wyników bez zapisanej maszyny.
  final StairMachine? machine;

  @override
  State<EnduranceView> createState() => _EnduranceViewState();
}

class _EnduranceViewState extends State<EnduranceView> {
  _WeekMetric _metric = _WeekMetric.minutes;

  /// Wybrany tydzień, licząc od najnowszego; po nowym treningu zostaje przy
  /// bieżącym.
  int _weeksAgo = 0;

  static double _distanceOf(List<EquipmentWeek> used) =>
      used.fold(0, (sum, week) => sum + (week.meters ?? 0));

  static double _climbOf(List<EquipmentWeek> used) =>
      used.fold(0, (sum, week) => sum + (week.climb?.meters ?? 0));

  WeekBar _bar(EnduranceWeek week) {
    final used = week.byEquipment(fallback: widget.machine);
    final (main, rest) = switch (_metric) {
      _WeekMetric.minutes => (
        week.hardTime.inSeconds / 60,
        week.easyTime.inSeconds / 60,
      ),
      _WeekMetric.distance => (_distanceOf(used), 0.0),
      _WeekMetric.climb => (_climbOf(used), 0.0),
    };
    return (week: week.week, main: main, rest: rest);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weeks = widget.history.weeksUntil(clock.now());
    final series = widget.history.series;
    return ListView(
      padding: progressListPadding,
      children: [
        if (weeks.isNotEmpty) _weeksCard(theme, weeks),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
          child: Text(
            tr('Protokoły', 'Protocols'),
            style: theme.textTheme.titleLarge,
          ),
        ),
        for (final series in series)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              child: ListTile(
                contentPadding: const EdgeInsets.fromLTRB(18, 8, 12, 8),
                title: Text(series.name, style: theme.textTheme.titleMedium),
                subtitle: TileDescription(
                  '${series.equipmentLabel} · '
                  '${formatShortDate(series.latest.date)}\n'
                  '${keepItems(series.latest.result.summary)}',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => widget.onOpen(series),
              ),
            ),
          ),
      ],
    );
  }

  Widget _weeksCard(ThemeData theme, List<EnduranceWeek> weeks) {
    final bars = [for (final week in weeks) _bar(week)];
    final selected = weeks.length - 1 - _weeksAgo.clamp(0, weeks.length - 1);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            SegmentedPills(
              labels: [for (final metric in _WeekMetric.values) metric.label],
              selected: _metric.index,
              onSelected: (index) =>
                  setState(() => _metric = _WeekMetric.values[index]),
            ),
            WeekBars(
              bars: bars,
              selected: selected,
              onSelected: (index) =>
                  setState(() => _weeksAgo = weeks.length - 1 - index),
              describe: _metric.describe,
            ),
            _details(theme, weeks[selected]),
          ],
        ),
      ),
    );
  }

  /// Wybrany tydzień w liczbach: czas w strefach i ruch na każdym sprzęcie.
  Widget _details(ThemeData theme, EnduranceWeek week) {
    final colors = theme.colorScheme;
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Text(formatWeek(week.week), style: theme.textTheme.titleMedium),
        if (week.entries.isEmpty)
          Text(
            tr('Bez treningu wytrzymałościowego', 'No endurance training'),
            style: muted,
          )
        else ...[
          _legend(
            theme,
            colors.primary,
            tr(
              'Intensywnie (Z3–Z5, tempo docelowe): '
                  '${formatMinutes(week.hardTime)}',
              'Hard (Z3–Z5, target pace): ${formatMinutes(week.hardTime)}',
            ),
          ),
          _legend(
            theme,
            colors.secondary,
            tr(
              'Lekko (Z1–Z2, przerwy, rozgrzewka): '
                  '${formatMinutes(week.easyTime)}',
              'Easy (Z1–Z2, recoveries, warm-up): '
                  '${formatMinutes(week.easyTime)}',
            ),
          ),
          for (final used in week.byEquipment(fallback: widget.machine))
            Text(
              [
                used.equipment.label,
                formatMinutes(used.time),
                if (used.meters case final meters?) formatDistance(meters),
                if (used.climb case final climb?) formatClimb(climb),
              ].map(noBreak).join(' · '),
              style: theme.textTheme.bodyMedium,
            ),
          if (_metric != _WeekMetric.minutes)
            Text(
              tr(
                'Dystans i przewyższenie są z samych odcinków wysiłku, bez '
                    'rozgrzewki i przerw.',
                'Distance and elevation come from the work intervals only, '
                    'without the warm-up and recoveries.',
              ),
              style: muted,
            ),
        ],
      ],
    );
  }

  Widget _legend(ThemeData theme, Color color, String text) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: [
      Container(
        width: 12,
        height: 12,
        margin: const EdgeInsets.only(top: 4),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
    ],
  );
}
