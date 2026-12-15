import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../domain/set_result.dart';
import '../domain/workout_session.dart';
import 'summary_screen.dart';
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

  bool get _isLast => _current == _session.workout.steps.length - 1;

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

  void _saveSet(int stepIndex, SetResult result) {
    _session.logSet(stepIndex, result);
    setState(() {});
  }

  void _undoSet(int stepIndex) {
    _session.undoLastSet(stepIndex);
    setState(() {});
  }

  Future<void> _finish() async {
    final done = _session.completedSets;
    final planned = _session.workout.workingSets;
    if (done == 0) return _abandon();
    if (done < planned) {
      final confirmed = await _confirm(
        title: 'Zakończyć trening?',
        message: 'Zapisane serie: $done z $planned.',
        action: 'Zakończ',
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
      final confirmed = await _confirm(
        title: 'Porzucić trening?',
        message: 'Zapisane serie przepadną.',
        action: 'Porzuć',
      );
      if (!confirmed) return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String action,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Wróć do treningu'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(action),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final steps = _session.workout.steps;
    final step = steps[_current];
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
            step: steps[index],
            results: _session.resultsFor(index),
            onSaveSet: (result) => _saveSet(index, result),
            onUndoSet: () => _undoSet(index),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RestBar(rest: step.exercise.hasRest ? step.exercise.rest : null),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _current == 0
                            ? null
                            : () => _goTo(_current - 1),
                        icon: const Icon(Icons.chevron_left),
                        label: const Text('Poprzednie'),
                      ),
                    ),
                    Expanded(
                      child: _isLast
                          ? FilledButton(
                              onPressed: _finish,
                              child: const Text('Zakończ trening'),
                            )
                          : FilledButton.icon(
                              onPressed: () => _goTo(_current + 1),
                              icon: const Icon(Icons.chevron_right),
                              iconAlignment: IconAlignment.end,
                              label: const Text('Następne'),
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
