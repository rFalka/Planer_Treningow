import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../data/plan_repository.dart';
import '../domain/errors.dart';
import '../domain/workout.dart';
import 'editor/name_dialog.dart';
import 'editor/plan_editor_screen.dart';
import 'widgets/async_content.dart';
import 'widgets/confirm_dialog.dart';
import 'workout_preview_screen.dart';

/// Wersja wpisywana przez pipeline wydania (--dart-define=APP_VERSION).
const _appVersion = String.fromEnvironment(
  'APP_VERSION',
  defaultValue: 'deweloperska',
);

/// Własne plany użytkownika, a pod nimi przykładowe.
class WorkoutsTab extends StatefulWidget {
  const WorkoutsTab({
    super.key,
    required this.plans,
    required this.samples,
    required this.history,
  });

  final EditablePlanRepository plans;
  final PlanRepository samples;
  final HistoryRepository history;

  @override
  State<WorkoutsTab> createState() => _WorkoutsTabState();
}

class _WorkoutsTabState extends State<WorkoutsTab> {
  /// Zwiększenie numeru wczytuje własne plany od nowa.
  int _version = 0;

  static String _newId() => 'plan-${clock.now().microsecondsSinceEpoch}';

  Future<void> _create() async {
    final result = await showNameDialog(
      context,
      title: 'Nowy plan',
      nameHint: 'np. OHP + podciąganie',
      descriptionHint: 'np. Blok 1, 6 tygodni',
    );
    if (result == null) return;
    final plan = TrainingPlan(
      id: _newId(),
      name: result.name,
      description: result.description,
    );
    if (await _change(() => widget.plans.save(plan))) await _edit(plan);
  }

  Future<void> _edit(TrainingPlan plan) async {
    final List<TrainingPlan> others;
    try {
      others = [
        ...await widget.plans.loadAll(),
        ...await widget.samples.loadAll(),
      ]..removeWhere((other) => other.id == plan.id);
    } on AppException catch (error) {
      _showMessage(error.message);
      return;
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlanEditorScreen(
          plan: plan,
          otherPlans: others,
          repository: widget.plans,
        ),
      ),
    );
    if (mounted) setState(() => _version++);
  }

  Future<void> _copy(TrainingPlan plan, {required String name}) async {
    final copy = plan.copyWith(id: _newId(), name: name);
    if (await _change(() => widget.plans.save(copy))) {
      _showMessage('Dodano do Twoich planów: $name');
    }
  }

  Future<void> _delete(TrainingPlan plan) async {
    final confirmed = await confirm(
      context,
      title: 'Usunąć plan?',
      message:
          '„${plan.name}” zniknie na stałe. '
          'Historia ukończonych treningów zostanie.',
      action: 'Usuń',
      cancel: 'Anuluj',
    );
    if (confirmed) await _change(() => widget.plans.delete(plan));
  }

  /// Wykonuje zmianę i odświeża listę. Zwraca, czy się udało.
  Future<bool> _change(Future<void> Function() action) async {
    try {
      await action();
      if (mounted) setState(() => _version++);
      return mounted;
    } on AppException catch (error) {
      _showMessage(error.message);
      return false;
    }
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    // Każda część wczytuje się osobno, żeby uszkodzony plik z własnym planem
    // nie zablokował pozostałych treningów.
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Text('Moje plany', style: theme.textTheme.labelLarge),
        const SizedBox(height: 8),
        AsyncContent<List<TrainingPlan>>(
          key: ValueKey(_version),
          load: widget.plans.loadAll,
          builder: (_, plans) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (plans.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Wpisz własny plan albo skopiuj przykładowy i zmień go.',
                    style: muted,
                  ),
                ),
              for (final plan in plans)
                _PlanSection(
                  plan: plan,
                  history: widget.history,
                  actions: [
                    IconButton(
                      onPressed: () => _edit(plan),
                      tooltip: 'Edytuj: ${plan.name}',
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    PopupMenuButton<VoidCallback>(
                      tooltip: 'Więcej: ${plan.name}',
                      onSelected: (action) => action(),
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: () =>
                              _copy(plan, name: '${plan.name} (kopia)'),
                          child: const Text('Powiel'),
                        ),
                        PopupMenuItem(
                          value: () => _delete(plan),
                          child: const Text('Usuń'),
                        ),
                      ],
                    ),
                  ],
                ),
            ],
          ),
        ),
        FilledButton.icon(
          onPressed: _create,
          icon: const Icon(Icons.add),
          label: const Text('Nowy plan'),
        ),
        const SizedBox(height: 32),
        Text('Przykładowe plany', style: theme.textTheme.labelLarge),
        const SizedBox(height: 8),
        AsyncContent<List<TrainingPlan>>(
          load: widget.samples.loadAll,
          builder: (_, plans) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final plan in plans)
                _PlanSection(
                  plan: plan,
                  history: widget.history,
                  actions: [
                    IconButton(
                      onPressed: () => _copy(plan, name: plan.name),
                      tooltip: 'Skopiuj do moich planów: ${plan.name}',
                      icon: const Icon(Icons.copy),
                    ),
                  ],
                ),
            ],
          ),
        ),
        Text('Wersja $_appVersion', style: muted),
      ],
    );
  }
}

/// Nagłówek planu z akcjami i lista jego treningów.
class _PlanSection extends StatelessWidget {
  const _PlanSection({
    required this.plan,
    required this.history,
    required this.actions,
  });

  final TrainingPlan plan;
  final HistoryRepository history;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(plan.name, style: theme.textTheme.titleLarge),
                    if (plan.description.isNotEmpty)
                      Text(
                        plan.description,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              ...actions,
            ],
          ),
          for (final workout in plan.workouts)
            _WorkoutCard(workout: workout, history: history),
        ],
      ),
    );
  }
}

class _WorkoutCard extends StatelessWidget {
  const _WorkoutCard({required this.workout, required this.history});

  final Workout workout;
  final HistoryRepository history;

  @override
  Widget build(BuildContext context) {
    final exercises = workout.exercisesIn(WorkoutPhase.main).length;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        title: Text(workout.name),
        subtitle: Text(
          [
            if (workout.description.isNotEmpty) workout.description,
            'Ćwiczenia: $exercises',
            'Serie: ${workout.workingSets}',
          ].join(' · '),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                WorkoutPreviewScreen(workout: workout, history: history),
          ),
        ),
      ),
    );
  }
}
