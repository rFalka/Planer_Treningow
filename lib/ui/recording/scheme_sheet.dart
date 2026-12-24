import 'package:material_ui/material_ui.dart';

import '../../data/plan_repository.dart';
import '../../domain/errors.dart';
import '../../domain/language.dart';
import '../../domain/recording/workout_scheme.dart';
import '../formatting.dart';
import '../settings_controller.dart';
import '../widgets/option_card.dart';
import '../widgets/option_sheet.dart';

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
  return showOptionSheet(context, (_) => _SchemeSheet(fromPlans: fromPlans));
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
    return OptionList(
      title: tr('Wybierz schemat', 'Choose a scheme'),
      children: [
        for (final (:title, :schemes, :isOwn) in sections)
          if (schemes.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            for (final scheme in schemes)
              OptionCard(
                title: scheme.name,
                description: keepUnits(scheme.protocol.outline),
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
                    : const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).pop(scheme),
              ),
          ],
      ],
    );
  }
}
