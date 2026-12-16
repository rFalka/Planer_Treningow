import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../domain/workout_session.dart';
import 'summary_screen.dart';
import 'widgets/confirm_dialog.dart';
import 'widgets/exercise_page.dart';
import 'widgets/rest_bar.dart';

/// Przebieg treningu: ćwiczenia przesuwane w bok, od rozgrzewki do końca.
class SessionScreen extends StatefulWidget {
  const SessionScreen({
    super.key,
    required this.session,
    required this.history,
  });

  final WorkoutSession session;
  final HistoryRepository history;

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends State<SessionScreen> {
  final _pages = PageController();
  int _current = 0;

  WorkoutSession get _session => widget.session;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _goTo(int index) => _pages.animateToPage(
    index,
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOut,
  );

  Future<void> _finish() async {
    final done = _session.completedSets;
    final planned = _session.workout.workingSets;
    if (done == 0) return _abandon();
    if (done < planned) {
      final confirmed = await confirm(
        context,
        title: 'Zakończyć trening?',
        message: 'Zapisane serie: $done z $planned.',
        action: 'Zakończ',
        cancel: 'Wróć do treningu',
      );
      if (!confirmed) return;
    }
    if (!mounted) return;
    final completed = _session.finish(clock.now());
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) =>
            SummaryScreen(workout: completed, history: widget.history),
      ),
    );
  }

  /// Wyjście bez zapisu. Pyta tylko wtedy, gdy jest co stracić.
  Future<void> _abandon() async {
    if (_session.completedSets > 0) {
      final confirmed = await confirm(
        context,
        title: 'Porzucić trening?',
        message: 'Zapisane serie przepadną.',
        action: 'Porzuć',
        cancel: 'Wróć do treningu',
      );
      if (!confirmed) return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final steps = _session.workout.steps;
    final step = steps[_current];
    final next = _session.nextStepAfter(_current);
    final block = _session.workout.blockAt(_current);
    final staysInBlock =
        next != null && next >= block.start && next < block.end;
    return PopScope(
      canPop: _session.completedSets == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _abandon();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            onPressed: _abandon,
            tooltip: 'Porzuć trening',
            icon: const Icon(Icons.close),
          ),
          title: Text(_session.workout.name),
          actions: [
            TextButton(
              onPressed: _finish,
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.onSurface,
              ),
              child: const Text('Zakończ'),
            ),
            const SizedBox(width: 8),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(28),
            child: _Progress(
              label: step.phase.label,
              position: _current + 1,
              total: steps.length,
            ),
          ),
        ),
        body: PageView.builder(
          controller: _pages,
          onPageChanged: (index) => setState(() => _current = index),
          itemCount: steps.length,
          itemBuilder: (_, index) => ExercisePage(
            session: _session,
            stepIndex: index,
            onChanged: () => setState(() {}),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RestBar(
                rest: step.exercise.rest,
                sideRest: step.exercise.sideRest,
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      flex: 2,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(padding: _compact),
                        onPressed: _current == 0
                            ? null
                            : () => _goTo(_current - 1),
                        icon: const Icon(Icons.chevron_left),
                        label: const Text('Poprzednie'),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: next == null
                          ? FilledButton(
                              onPressed: _finish,
                              child: const Text('Zakończ trening'),
                            )
                          : FilledButton.icon(
                              style: FilledButton.styleFrom(padding: _compact),
                              onPressed: () => _goTo(next),
                              icon: const Icon(Icons.chevron_right),
                              iconAlignment: IconAlignment.end,
                              label: Text(
                                staysInBlock && step.recordsResults
                                    ? 'Następne w superserii'
                                    : 'Następne',
                                textAlign: TextAlign.center,
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Margines przycisków na dole, żeby napis mieścił się w jednym wierszu.
const _compact = EdgeInsets.symmetric(horizontal: 12);

class _Progress extends StatelessWidget {
  const _Progress({
    required this.label,
    required this.position,
    required this.total,
  });

  final String label;
  final int position;
  final int total;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(child: Text(label, overflow: TextOverflow.ellipsis)),
              Text('$position z $total'),
            ],
          ),
        ),
        const SizedBox(height: 4),
        LinearProgressIndicator(
          value: position / total,
          color: colors.onSurface,
          backgroundColor: colors.surfaceContainerHighest,
        ),
      ],
    );
  }
}
