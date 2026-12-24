import 'package:material_ui/material_ui.dart';

import '../../domain/heart_rate_analysis.dart';
import '../../domain/heart_rate_zones.dart';
import '../../domain/language.dart';
import '../formatting.dart';
import 'section_card.dart';

/// Czas w strefach tętna, od Z5.
class HeartRateZonesCard extends StatelessWidget {
  const HeartRateZonesCard(
    this.analysis, {
    super.key,
    required this.onEdit,
    this.source,
  });

  final HeartRateAnalysis analysis;

  /// Czyje to strefy, np. „Strefy z zegarka”; `null`, gdy to oczywiste.
  final String? source;

  /// Otwiera zmianę stref.
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final zones = analysis.zones;
    final times = analysis.timeInZones;
    if (zones == null || times == null) {
      return SectionCard(
        title: tr('Strefy', 'Zones'),
        children: [
          Text(
            tr(
              'Bez tętna maksymalnego nie da się policzyć stref, czasu '
                  'powyżej 90% i TRIMP.',
              'Zones, time above 90% and TRIMP cannot be worked out without '
                  'the maximum heart rate.',
            ),
            style: theme.textTheme.bodyMedium,
          ),
          FilledButton.tonal(
            onPressed: onEdit,
            child: Text(
              tr('Podaj tętno maksymalne', 'Enter the maximum heart rate'),
            ),
          ),
        ],
      );
    }
    final all = times.fold(Duration.zero, (sum, time) => sum + time);
    final clocks = formatClocks(times);
    return SectionCard(
      title: tr('Strefy', 'Zones'),
      note: _noteOn(zones, highest: analysis.highest),
      children: [
        for (var zone = HeartRateZones.count; zone >= 0; zone--)
          if (zone > 0 || times[0] * 100 >= all)
            _ZoneRow(
              name: zone == 0 ? tr('< Z1', '< Z1') : 'Z$zone',
              range: zone == 0
                  ? tr(
                      'poniżej ${zones.starts.first}',
                      'below ${zones.starts.first}',
                    )
                  : zones.rangeOf(zone),
              clock: clocks[zone],
              share: times[zone].inSeconds / all.inSeconds,
            ),
        Row(
          children: [
            Expanded(
              child: Text(
                switch (source) {
                  final source? => tr(
                    '$source, maks. ${zones.max}',
                    '$source, max ${zones.max}',
                  ),
                  null => tr(
                    'Tętno maksymalne: ${zones.max}',
                    'Maximum heart rate: ${zones.max}',
                  ),
                },
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            TextButton(
              onPressed: onEdit,
              child: Text(tr('Zmień strefy', 'Change the zones')),
            ),
          ],
        ),
      ],
    );
  }
}

/// Co jest nie tak ze strefami albo na co przy nich uważać.
String? _noteOn(HeartRateZones zones, {required int highest}) {
  final notes = [
    if (highest > zones.max)
      tr(
        'W tym treningu tętno doszło do $highest, więc maksymalne jest '
            'wyższe, niż podano. Popraw je, a strefy przeliczą się same.',
        'In this workout the heart rate reached $highest, so the maximum '
            'is higher than given. Correct it and the zones will be '
            'worked out again.',
      ),
    if (zones.threshold case final threshold?)
      tr(
        'Zegarek liczy te granice od progu mleczanowego: $threshold, czyli '
            '${(threshold / zones.max * 100).round()}% maksymalnego. Czasu '
            'w strefach nie porównuj z treningami, w których liczyły się od '
            'maksymalnego.',
        'The watch works these limits out from the lactate threshold: '
            '$threshold, or ${(threshold / zones.max * 100).round()}% of the '
            'maximum. Do not compare the time in zones with workouts where '
            'they came from the maximum.',
      ),
  ];
  return notes.isEmpty ? null : notes.join('\n\n');
}

/// Jedna strefa: zakres tętna, pasek i czas z udziałem w treningu.
class _ZoneRow extends StatelessWidget {
  const _ZoneRow({
    required this.name,
    required this.range,
    required this.clock,
    required this.share,
  });

  final String name;
  final String range;
  final String clock;
  final double share;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 5,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          spacing: 8,
          children: [
            Text(name, style: theme.textTheme.titleSmall),
            Expanded(child: Text(range, style: muted)),
            Text(
              '$clock · ${(share * 100).round()}%',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: Container(
            height: 8,
            color: colors.surfaceContainerHighest,
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: share,
              child: Container(color: colors.tertiary),
            ),
          ),
        ),
      ],
    );
  }
}
