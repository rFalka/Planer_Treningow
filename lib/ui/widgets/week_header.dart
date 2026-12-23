import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../../domain/week_results.dart';
import '../formatting.dart';

/// Daty tygodnia i ile w nim zrobiono, np. „14–20 gru · 3 z 4 treningów”.
class WeekHeader extends StatelessWidget {
  const WeekHeader(this.week, {super.key});

  final WeekResults week;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 10),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        children: [
          Semantics(
            header: true,
            child: Text(
              formatWeek(week.week),
              style: theme.textTheme.titleLarge,
            ),
          ),
          Text(
            week.isOver ? describeAttendance([week]) : _soFar(week),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  static String _soFar(WeekResults week) {
    final count = countOf(
      week.done.length,
      tr('trening', 'workout'),
      tr('treningi', 'workouts'),
      tr('treningów', 'workouts'),
    );
    return tr('na razie $count', '$count so far');
  }
}

/// Ile treningów zrobiono z przewidzianych, np. „3 z 4 treningów”.
String describeAttendance(List<WeekResults> weeks) {
  final done = weeks.fold(0, (sum, week) => sum + week.done.length);
  final planned = weeks.fold(0, (sum, week) => sum + week.planned);
  return done == 0
      ? tr('bez treningów', 'no workouts')
      : tr(
          '$done z $planned ${planned == 1 ? 'treningu' : 'treningów'}',
          '$done of $planned ${planned == 1 ? 'workout' : 'workouts'}',
        );
}
