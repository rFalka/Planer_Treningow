import 'package:material_ui/material_ui.dart';

import '../../domain/completed_workout.dart';
import '../../domain/idle_weeks.dart';
import '../../domain/language.dart';
import '../../domain/plan_block.dart';
import '../../domain/training_break.dart';
import '../../domain/training_plan.dart';
import '../../domain/training_week.dart';
import '../formatting.dart';

/// Stan planu podzielonego na tygodnie, nad jego treningami: który to tydzień,
/// wybór początku, pytanie o opuszczone tygodnie albo koniec planu.
class PlanWeekCard extends StatelessWidget {
  const PlanWeekCard({
    super.key,
    required this.plan,
    required this.history,
    required this.now,
    required this.onChanged,
  });

  final TrainingPlan plan;

  /// Ukończone treningi; bez nich (`null`) nie wiadomo, czy jakiś tydzień był
  /// opuszczony, więc karta o to nie pyta.
  final List<CompletedWorkout>? history;
  final DateTime now;

  /// Dostaje plan z nowym początkiem albo z decyzją o opuszczonych
  /// tygodniach.
  final ValueChanged<TrainingPlan> onChanged;

  @override
  Widget build(BuildContext context) => switch (plan.stageAt(now)) {
    PlanStage.open => const SizedBox.shrink(),
    PlanStage.unscheduled => _start(context),
    PlanStage.upcoming => _upcoming(context),
    PlanStage.running => switch (_idleWeeks) {
      final idle? => _idle(context, idle),
      null => _running(context),
    },
    PlanStage.finished => switch (_idleWeeks) {
      final idle? => _idle(context, idle),
      null => _finished(context),
    },
  };

  /// Tydzień z samym testem nie ma treningów pod kartą.
  bool get _showsWorkouts => plan.workoutsAt(now).isNotEmpty;

  IdleWeeks? get _idleWeeks => switch (history) {
    final history? => IdleWeeks.of(plan, history, now),
    null => null,
  };

  Widget _start(BuildContext context) => _StateCard(
    icon: Icons.event_outlined,
    title: tr('Kiedy zaczynasz?', 'When do you start?'),
    text: tr(
      '${formatWeekCount(plan.weekCount)}, liczone od poniedziałku. Bez '
          'wyboru plan zacznie się w tygodniu pierwszego treningu.',
      '${formatWeekCount(plan.weekCount)}, counted from a Monday. If you do '
          'not choose, the plan starts in the week of the first workout.',
    ),
    actions: [
      FilledButton.tonal(
        onPressed: () => _changeStart(context),
        child: Text(tr('Wybierz początek', 'Choose the start')),
      ),
    ],
  );

  Widget _upcoming(BuildContext context) {
    final start = plan.schedule!.start.monday;
    final left = formatDaysLeft(calendarDays(now, start));
    return _StateCard(
      icon: Icons.event_outlined,
      title: tr(
        'Start ${formatShortDate(start)}',
        'Starts ${formatShortDate(start)}',
      ),
      text: [
        tr('Zaczynasz $left.', 'You start $left.'),
        if (_showsWorkouts)
          tr(
            'Poniżej treningi z pierwszego tygodnia.',
            'Below are the workouts from the first week.',
          ),
      ].join(' '),
    );
  }

  Widget _running(BuildContext context) {
    final week = plan.weekAt(now)!;
    return _StateCard(
      icon: week.isDeload ? Icons.spa_outlined : Icons.calendar_today_rounded,
      title: tr(
        'Tydzień ${week.number} z ${plan.weekCount}',
        'Week ${week.number} of ${plan.weekCount}',
      ),
      text: [
        plan.blockName(week.blockIndex),
        if (week.block.needsDeloadMark) 'deload',
        formatWeek(TrainingWeek.of(now)),
      ].join(' · '),
      child: _WeekStrip(plan: plan, current: week),
    );
  }

  Widget _idle(BuildContext context, IdleWeeks idle) {
    final isOne = idle.first == idle.last;
    final shift = formatWeekCount(idle.shift);
    final keepsFixed = plan.fixedTests.any((test) => !test.date.isBefore(now));
    return _StateCard(
      icon: Icons.event_busy_outlined,
      title: isOne
          ? tr(
              'Tydzień ${idle.first} bez treningu',
              'No workouts in week ${idle.first}',
            )
          : tr(
              'Tygodnie ${idle.first}–${idle.last} bez treningu',
              'No workouts in weeks ${idle.first}–${idle.last}',
            ),
      text: [
        tr(
          'Możesz wrócić do tygodnia ${idle.first}: reszta planu przesunie '
              'się wtedy o $shift. Możesz też iść dalej.',
          'You can go back to week ${idle.first}: the rest of the plan then '
              'moves by $shift. You can also move on.',
        ),
        if (keepsFixed)
          tr(
            'Testy ze stałą datą się nie przesuną.',
            'Tests with a fixed date will not move.',
          ),
      ].join(' '),
      actions: [
        FilledButton.tonal(
          onPressed: () => onChanged(idle.repeat()),
          child: Text(
            isOne
                ? tr(
                    'Powtórz tydzień ${idle.first}',
                    'Repeat week ${idle.first}',
                  )
                : tr(
                    'Wróć do tygodnia ${idle.first}',
                    'Go back to week ${idle.first}',
                  ),
          ),
        ),
        OutlinedButton(
          onPressed: () => onChanged(idle.moveOn()),
          child: Text(switch (idle.next) {
            final next? => tr(
              'Przejdź do tygodnia $next',
              'Go on to week $next',
            ),
            null => tr('Zakończ plan', 'Finish the plan'),
          }),
        ),
      ],
    );
  }

  Widget _finished(BuildContext context) {
    final schedule = plan.schedule!;
    final dates = formatWeeks(schedule.start, schedule.weekOf(plan.weekCount));
    return _StateCard(
      icon: Icons.task_alt_rounded,
      title: tr('Plan ukończony', 'Plan finished'),
      text: [
        '${formatWeekCount(plan.weekCount)}, $dates.',
        if (_showsWorkouts)
          tr(
            'Poniżej treningi z ostatniego tygodnia.',
            'Below are the workouts from the last week.',
          ),
      ].join(' '),
      actions: [
        OutlinedButton(
          onPressed: () => _changeStart(context),
          child: Text(tr('Zacznij od nowa', 'Start again')),
        ),
      ],
    );
  }

  Future<void> _changeStart(BuildContext context) async {
    final changed = await choosePlanStart(context, plan, now);
    if (changed != null) onChanged(changed);
  }
}

/// Pyta, od którego poniedziałku plan się zaczyna, i zwraca plan z tym
/// początkiem; `null` oznacza rezygnację.
Future<TrainingPlan?> choosePlanStart(
  BuildContext context,
  TrainingPlan plan,
  DateTime now,
) async {
  final current = TrainingWeek.of(now);
  final week = await showDialog<TrainingWeek>(
    context: context,
    builder: (dialog) => SimpleDialog(
      title: Text(tr('Początek planu', 'Plan start')),
      children: [
        for (final (week, label) in [
          (
            current,
            tr(
              'Ten poniedziałek, ${formatShortDate(current.monday)}',
              'This Monday, ${formatShortDate(current.monday)}',
            ),
          ),
          (
            current.next,
            tr(
              'Następny poniedziałek, ${formatShortDate(current.next.monday)}',
              'Next Monday, ${formatShortDate(current.next.monday)}',
            ),
          ),
        ])
          SimpleDialogOption(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            onPressed: () => Navigator.of(dialog).pop(week),
            child: Text(label),
          ),
        SimpleDialogOption(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          onPressed: () async {
            final navigator = Navigator.of(dialog);
            final picked = await showDatePicker(
              context: dialog,
              initialDate: current.monday,
              // Kto ćwiczył już według planu, może podać dawniejszy początek.
              firstDate: DateTime(now.year - 1, now.month, now.day),
              lastDate: DateTime(now.year + 1, now.month, now.day),
              selectableDayPredicate: (day) => day.weekday == DateTime.monday,
              helpText: tr('Poniedziałek na początek', 'Monday to start on'),
            );
            if (picked != null) navigator.pop(TrainingWeek.of(picked));
          },
          child: Text(
            tr('Inny dzień, także dawniejszy', 'Another date, also a past one'),
          ),
        ),
      ],
    ),
  );
  return week == null ? null : plan.startingIn(week, now: now);
}

/// Karta z ikoną, tytułem, opisem i przyciskami pod spodem.
class _StateCard extends StatelessWidget {
  const _StateCard({
    required this.icon,
    required this.title,
    required this.text,
    this.actions = const [],
    this.child,
  });

  final IconData icon;
  final String title;
  final String text;
  final List<Widget> actions;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: [
              Row(
                spacing: 8,
                children: [
                  Icon(icon, color: colors.primary, size: 22),
                  Expanded(
                    child: Text(title, style: theme.textTheme.titleMedium),
                  ),
                ],
              ),
              Text(
                text,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              if (child case final child?)
                Padding(padding: const EdgeInsets.only(top: 6), child: child),
              if (actions.isNotEmpty) const SizedBox(height: 2),
              ...actions,
            ],
          ),
        ),
      ),
    );
  }
}

/// Tygodnie planu jako rząd kresek: zrobione, bieżący i te przed nami.
/// Między blokami jest większy odstęp.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({required this.plan, required this.current});

  final TrainingPlan plan;
  final PlanWeek current;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // Przy długim planie kreski są wąskie, więc odstępy też maleją.
    final gap = plan.weekCount > 24 ? 1.0 : 3.0;
    var number = 0;
    return ExcludeSemantics(
      child: SizedBox(
        height: 5,
        child: Row(
          children: [
            for (final (index, block) in plan.blocks.indexed)
              for (var week = 1; week <= block.weeks!; week++)
                Expanded(
                  child: Container(
                    margin: EdgeInsets.only(
                      left: ++number == 1
                          ? 0
                          : week == 1 && index > 0
                          ? gap * 2.5
                          : gap,
                    ),
                    decoration: BoxDecoration(
                      color: number == current.number
                          ? colors.primary
                          : number < current.number
                          ? colors.primary.withValues(alpha: 0.4)
                          : colors.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
