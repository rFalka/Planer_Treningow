import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/heart_rate_zones.dart';
import '../../domain/language.dart';
import '../../domain/recording/heart_rate_overlay.dart';
import '../../domain/recording/recording_analysis.dart';
import '../../domain/recording/workout_series.dart';
import '../formatting.dart';
import '../palette.dart';
import '../widgets/chart_axis.dart';
import '../widgets/time_chart.dart';
import 'channel_charts_card.dart';
import 'series_numbers.dart';

/// Jak wygląda legenda wykresu.
enum OverlayLegend {
  /// Dotknięcie treningu go wyróżnia.
  tappable,

  /// Gęstsza, na obraz.
  compact,

  /// Kolory objaśnia legenda sąsiedniego wykresu.
  hidden,
}

/// Tętno kolejnych treningów na jednym wykresie, a nad nim legenda, która
/// jest też tabelą z liczbami.
///
/// Im późniejszy trening, tym mocniejszy odcień. Gdy linii jest dużo, sam
/// odcień nie wystarcza, więc dotknięcie treningu w legendzie zostawia
/// w kolorze tylko jego linię.
class HeartRateOverlayChart extends StatefulWidget {
  const HeartRateOverlayChart(
    this.overlay, {
    super.key,
    required this.numbers,
    required this.zones,
    this.legend = OverlayLegend.tappable,
    this.height = 240,
  });

  final HeartRateOverlay overlay;
  final SeriesNumbers numbers;
  final HeartRateZones? zones;
  final OverlayLegend legend;
  final double height;

  @override
  State<HeartRateOverlayChart> createState() => _HeartRateOverlayChartState();
}

class _HeartRateOverlayChartState extends State<HeartRateOverlayChart> {
  /// Wskazana chwila. Osobno, żeby ruch palca nie rysował od nowa całej karty.
  final _pointed = ValueNotifier<Duration?>(null);

  /// Wyróżnione treningi; pusty zbiór zostawia w kolorze wszystkie.
  final _picked = <RecordingAnalysis>{};

  HeartRateOverlay get _overlay => widget.overlay;

  @override
  void didUpdateWidget(HeartRateOverlayChart old) {
    super.didUpdateWidget(old);
    if (old.overlay != widget.overlay) _pointed.value = null;
  }

  @override
  void dispose() {
    _pointed.dispose();
    super.dispose();
  }

  bool _isShown(RecordingAnalysis workout) =>
      _picked.isEmpty || _picked.contains(workout);

  void _toggle(RecordingAnalysis workout) => setState(
    () => _picked.contains(workout)
        ? _picked.remove(workout)
        : _picked.add(workout),
  );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final workouts = _overlay.workouts;
    final shades = shadesOf(
      colors.tertiary,
      on: colors.surfaceContainer,
      count: workouts.length,
    );
    final entries = [
      for (final (index, workout) in workouts.indexed)
        (
          index: index,
          isShown: _isShown(workout),
          color: _isShown(workout) ? shades[index] : colors.outlineVariant,
        ),
    ];
    return ValueListenableBuilder(
      valueListenable: _pointed,
      builder: (context, moment, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          if (widget.legend != OverlayLegend.hidden)
            _Legend(
              caption: moment == null
                  ? widget.numbers.labelOf(SeriesMetric.effortBeats)
                  : _overlay.describe(moment, formatClock),
              entries: [
                for (final (:index, :isShown, :color) in entries)
                  (
                    name: widget.numbers.nameOf(workouts[index]),
                    value: moment == null
                        ? workouts[index].effortBeats
                        : _overlay.beatsAt(index, moment),
                    color: color,
                    isPicked: _picked.contains(workouts[index]),
                    isShown: isShown,
                  ),
              ],
              onTap: widget.legend == OverlayLegend.tappable
                  ? (index) => _toggle(workouts[index])
                  : null,
            ),
          TimeChart(
            height: widget.height,
            lines: [
              // Wyszarzone leżą pod spodem, a im późniejszy trening, tym wyżej.
              for (final isShown in [false, true])
                for (final entry in entries)
                  if (entry.isShown == isShown)
                    (
                      values: _overlay.beats[entry.index],
                      color: entry.color,
                      width: isShown ? (_picked.isEmpty ? 1.8 : 2.4) : 1.4,
                    ),
            ],
            axis: HeartRateAxis(widget.zones),
            window: _overlay.whole,
            bands: splitBands(_overlay.split),
            pointed: moment,
            onPointed: (moment) => _pointed.value = moment,
            semanticsLabel: tr(
              'Tętno z ${workouts.length} treningów na jednej osi: '
                  '${_overlay.name}',
              'Heart rate from ${workouts.length} workouts on one axis: '
                  '${_overlay.name}',
            ),
          ),
        ],
      ),
    );
  }
}

typedef _LegendEntry = ({
  String name,
  double? value,
  Color color,
  bool isPicked,
  bool isShown,
});

/// Treningi w kilku kolumnach: kolor linii, data i tętno.
class _Legend extends StatelessWidget {
  const _Legend({
    required this.caption,
    required this.entries,
    required this.onTap,
  });

  /// Co znaczą liczby.
  final String caption;
  final List<_LegendEntry> entries;

  /// Dostaje numer dotkniętego treningu; `null`, gdy nie da się ich dotknąć.
  final ValueChanged<int>? onTap;

  /// Szerokość, w której zmieści się najdłuższa nazwa.
  double _widthOf(TextScaler scaler) =>
      scaler.scale(
        entries.map((entry) => entry.name.length).reduce(math.max) * 7,
      ) +
      scaler.scale(28) +
      46;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 2,
      children: [
        Text(
          caption,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = math.max(
              1,
              constraints.maxWidth ~/
                  _widthOf(MediaQuery.textScalerOf(context)),
            );
            return Column(
              children: [
                for (var row = 0; row < entries.length; row += columns)
                  Row(
                    // Na obrazie nie ma marginesów na palec, więc kolumny
                    // muszą stać dalej od siebie.
                    spacing: onTap == null ? 20 : 6,
                    children: [
                      for (var index = row; index < row + columns; index++)
                        Expanded(
                          child: index < entries.length
                              ? _LegendCell(
                                  entries[index],
                                  onTap: onTap == null
                                      ? null
                                      : () => onTap!(index),
                                )
                              : const SizedBox.shrink(),
                        ),
                    ],
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Jeden trening w legendzie; z [onTap] da się go wyróżnić.
class _LegendCell extends StatelessWidget {
  const _LegendCell(this.entry, {required this.onTap});

  final _LegendEntry entry;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final ink = entry.isShown ? colors.onSurface : colors.onSurfaceVariant;
    final content = Row(
      spacing: 6,
      children: [
        Container(
          width: 14,
          height: 4,
          decoration: BoxDecoration(
            color: entry.color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              entry.name,
              style: theme.textTheme.bodySmall?.copyWith(color: ink),
            ),
          ),
        ),
        Text(
          entry.value?.round().toString() ?? '–',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: ink,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
    final onTap = this.onTap;
    if (onTap == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: content,
      );
    }
    return Semantics(
      button: true,
      selected: entry.isPicked,
      child: Material(
        color: entry.isPicked
            ? colors.surfaceContainerHighest
            : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
            child: content,
          ),
        ),
      ),
    );
  }
}
