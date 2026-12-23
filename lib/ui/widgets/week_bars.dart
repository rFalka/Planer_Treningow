import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/training_week.dart';
import '../formatting.dart';

/// Tydzień na wykresie: [main] to dolna, mocna część słupka, a [rest]
/// jaśniejsza nad nią.
typedef WeekBar = ({TrainingWeek week, double main, double rest});

/// Słupki kolejnych tygodni. Dotknięcie wybiera tydzień, o którym mówi opis
/// pod wykresem.
class WeekBars extends StatelessWidget {
  const WeekBars({
    super.key,
    required this.bars,
    required this.selected,
    required this.onSelected,
    required this.describe,
  });

  /// Od najstarszego.
  final List<WeekBar> bars;
  final int selected;
  final ValueChanged<int> onSelected;

  /// Wartość z jednostką, np. „90 min”.
  final String Function(double value) describe;

  static const _height = 150.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final small = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final highest = bars.fold(
      0.0,
      (highest, bar) => math.max(highest, bar.main + bar.rest),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Row(
          spacing: 8,
          children: [
            Text(describe(highest), style: small),
            const Expanded(child: Divider()),
          ],
        ),
        SizedBox(
          height: _height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (index, bar) in bars.indexed)
                Expanded(child: _bar(colors, index, bar, highest)),
            ],
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(formatShortDate(bars.first.week.monday), style: small),
            if (bars.length > 1)
              Text(formatShortDate(bars.last.week.monday), style: small),
          ],
        ),
      ],
    );
  }

  Widget _bar(ColorScheme colors, int index, WeekBar bar, double highest) {
    double heightOf(double value) =>
        highest == 0 ? 0 : value / highest * _height;
    final isSelected = index == selected;
    return Semantics(
      button: true,
      selected: isSelected,
      label: '${formatWeek(bar.week)}: ${describe(bar.main + bar.rest)}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelected(index),
        child: Center(
          child: Opacity(
            opacity: isSelected ? 1 : 0.55,
            child: Container(
              // Przy kilku tygodniach słupek na całą szerokość byłby klockiem.
              constraints: const BoxConstraints(maxWidth: 34),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(5)),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Container(
                    height: heightOf(bar.rest),
                    color: colors.secondary,
                  ),
                  Container(
                    // Pusty tydzień zostawia kreskę, żeby było go widać.
                    height: math.max(3, heightOf(bar.main)),
                    color: bar.main + bar.rest == 0
                        ? colors.surfaceContainerHighest
                        : colors.primary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
