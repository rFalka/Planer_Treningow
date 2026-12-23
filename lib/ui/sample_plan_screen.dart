import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../domain/language.dart';
import '../domain/training_plan.dart';
import 'theme.dart';
import 'widgets/large_title_bar.dart';
import 'widgets/workout_cards.dart';

/// Przykładowy plan: można z niego ćwiczyć albo skopiować go do swoich.
///
/// Zamyka się wartością `true`, gdy użytkownik chce kopię.
class SamplePlanScreen extends StatelessWidget {
  const SamplePlanScreen({
    super.key,
    required this.plan,
    required this.history,
  });

  final TrainingPlan plan;
  final HistoryRepository history;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: LargeTitleBar(title: plan.name),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 0, screenPadding, 24),
        children: [
          if (plan.description.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                plan.description,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          WorkoutCards(plan: plan, history: history, now: clock.now()),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(screenPadding),
        child: FilledButton.tonalIcon(
          onPressed: () => Navigator.of(context).pop(true),
          icon: const Icon(Icons.copy_rounded),
          label: Text(tr('Skopiuj do moich planów', 'Copy to my plans')),
        ),
      ),
    );
  }
}
