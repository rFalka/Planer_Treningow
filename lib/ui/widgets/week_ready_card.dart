import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../../domain/trainer_results.dart';
import '../../domain/week_results.dart';
import '../formatting.dart';
import '../results_outbox.dart';
import '../send_results_screen.dart';
import '../settings_controller.dart';
import 'week_header.dart';

/// Przypomnienie o wysłaniu wyników, gdy tydzień jest gotowy, osobno dla
/// każdego trenera. Znika po wysłaniu; bez gotowego tygodnia nic nie zajmuje.
///
/// Stoi na podsumowaniu po treningu i nad planami, więc kto nie wyśle wyników
/// od razu, znajdzie je później w zakładce Treningi.
class WeekReadyCards extends StatefulWidget {
  const WeekReadyCards({
    super.key,
    required this.outbox,
    required this.now,
    this.planId,
    this.padding = const EdgeInsets.only(bottom: 14),
  });

  final ResultsOutbox outbox;
  final DateTime now;

  /// Tylko trener, od którego jest ten plan; `null` oznacza wszystkich.
  final String? planId;
  final EdgeInsets padding;

  @override
  State<WeekReadyCards> createState() => _WeekReadyCardsState();
}

class _WeekReadyCardsState extends State<WeekReadyCards> {
  /// Plany i historia; `null`, dopóki się nie wczytają albo gdy się nie da.
  /// O błędzie odczytu mówią wtedy same listy.
  ResultsSource? _source;
  late final StreamSubscription<void> _changes;

  @override
  void initState() {
    super.initState();
    _changes = widget.outbox.history.changes.listen((_) => _load());
    _load();
  }

  @override
  void dispose() {
    unawaited(_changes.cancel());
    super.dispose();
  }

  void _load() {
    widget.outbox.load().then((source) {
      if (mounted) setState(() => _source = source);
    }, onError: (Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    final sharing = SettingsScope.maybeOf(context)?.current.resultSharing;
    final source = _source;
    if (source == null || sharing == null || !sharing.reminds) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final results in TrainerResults.of(
          source.plans,
          source.history,
          sharing,
        ))
          if (widget.planId == null || results.includesPlan(widget.planId))
            if (results.readyAt(widget.now) case final weeks
                when weeks.isNotEmpty)
              Padding(
                padding: widget.padding,
                child: _WeekReadyCard(
                  trainer: results.trainer,
                  weeks: weeks,
                  onOpen: () => Navigator.of(context).push(
                    SendResultsScreen.route(
                      widget.outbox,
                      planId: results.planIds.first,
                      onlyReady: true,
                    ),
                  ),
                ),
              ),
      ],
    );
  }
}

class _WeekReadyCard extends StatelessWidget {
  const _WeekReadyCard({
    required this.trainer,
    required this.weeks,
    required this.onOpen,
  });

  final String trainer;

  /// Gotowe tygodnie, od najstarszego.
  final List<WeekResults> weeks;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: [
            Row(
              spacing: 8,
              children: [
                Icon(Icons.outbox_rounded, color: colors.primary, size: 22),
                Expanded(
                  child: Text(
                    tr('Wyniki dla trenera', 'Results for your coach'),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            Text(
              [
                '${formatWeeks(weeks.first.week, weeks.last.week)} · '
                    '${describeAttendance(weeks)}',
                if (trainer.isNotEmpty)
                  tr('Trener: $trainer', 'Coach: $trainer'),
              ].join('\n'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            FilledButton.tonal(
              onPressed: onOpen,
              child: Text(tr('Podsumuj i wyślij', 'Review and send')),
            ),
          ],
        ),
      ),
    );
  }
}
