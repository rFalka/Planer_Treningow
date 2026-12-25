import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../../domain/plan_block.dart';
import '../widgets/value_stepper.dart';

/// Wybór tygodnia, od którego obowiązuje zmiana. Numery liczą się w całym
/// planie, jak na liście bloków.
class WeekStepper extends StatelessWidget {
  const WeekStepper({
    super.key,
    required this.weeks,
    required this.fromWeek,
    required this.onChanged,
    this.background,
  });

  final BlockWeeks weeks;

  /// Tydzień bloku; najwcześniej drugi.
  final int fromWeek;
  final ValueChanged<int> onChanged;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final week = weeks.first + fromWeek - 1;
    return Row(
      children: [
        Expanded(
          child: Text(
            tr('Od tygodnia', 'From week'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        ValueStepper(
          value: '$week',
          semanticsLabel: tr('Od tygodnia $week', 'From week $week'),
          lessTooltip: tr('Tydzień wcześniej', 'One week earlier'),
          moreTooltip: tr('Tydzień później', 'One week later'),
          background: background,
          onLess: fromWeek > 2 ? () => onChanged(fromWeek - 1) : null,
          onMore: fromWeek < weeks.count ? () => onChanged(fromWeek + 1) : null,
        ),
      ],
    );
  }
}
