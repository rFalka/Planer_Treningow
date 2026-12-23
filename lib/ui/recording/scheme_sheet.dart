import 'package:material_ui/material_ui.dart';

import '../../data/plan_repository.dart';
import '../../domain/errors.dart';
import '../../domain/language.dart';
import '../../domain/recording/workout_scheme.dart';
import '../settings_controller.dart';

/// Pyta, który schemat położyć na zapisie: własny, z planu albo gotowy.
/// `null`, gdy użytkownik zamknął okno.
Future<WorkoutScheme?> chooseScheme(
  BuildContext context, {
  required PlanRepository plans,
}) async {
  var fromPlans = const <WorkoutScheme>[];
  try {
    fromPlans = WorkoutScheme.fromPlans(await plans.loadAll());
  } on AppException {
    // Bez planów zostają gotowe i własne schematy.
  }
  if (!context.mounted) return null;
  return showModalBottomSheet<WorkoutScheme>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _SchemeSheet(fromPlans: fromPlans),
  );
}

class _SchemeSheet extends StatelessWidget {
  const _SchemeSheet({required this.fromPlans});

  final List<WorkoutScheme> fromPlans;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = SettingsScope.of(context);
    final own = settings.current.schemes;
    final sections = [
      (title: tr('Moje', 'Mine'), schemes: own, isOwn: true),
      (
        title: tr('Z moich planów', 'From my plans'),
        schemes: fromPlans,
        isOwn: false,
      ),
      (
        title: tr('Gotowe', 'Ready-made'),
        schemes: WorkoutScheme.common,
        isOwn: false,
      ),
    ];
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            tr('Wybierz schemat', 'Choose a scheme'),
            style: theme.textTheme.titleLarge,
          ),
        ),
        for (final (:title, :schemes, :isOwn) in sections)
          if (schemes.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
              child: Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            for (final scheme in schemes)
              ListTile(
                contentPadding: const EdgeInsets.only(left: 24, right: 12),
                title: Text(scheme.name),
                subtitle: Text(scheme.protocol.outline),
                trailing: isOwn
                    ? IconButton(
                        icon: const Icon(Icons.delete_outline_rounded),
                        tooltip: tr(
                          'Usuń schemat ${scheme.name}',
                          'Remove the scheme ${scheme.name}',
                        ),
                        onPressed: () => settings.change(
                          settings.current.withoutScheme(scheme),
                        ),
                      )
                    : null,
                onTap: () => Navigator.of(context).pop(scheme),
              ),
          ],
      ],
    );
  }
}
