import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../countdown_controller.dart';
import '../formatting.dart';
import '../theme.dart';
import 'circle_button.dart';
import 'countdown_ring.dart';

/// Co robi się po przerwie: opis na karcie pod kręgiem.
typedef RestTarget = ({String label, String title, String subtitle});

/// Przerwa na cały ekran: czas widoczny z daleka, a pod nim następna seria.
class RestView extends StatelessWidget {
  const RestView({
    super.key,
    required this.controller,
    required this.title,
    required this.target,
    required this.onMinimize,
    required this.onPeek,
    required this.onDone,
    this.savedSet,
  });

  final CountdownController controller;
  final String title;
  final RestTarget target;

  /// Wynik, po którym zaczęła się przerwa, np. „12 powt. × 7,5 kg”.
  final String? savedSet;

  /// Zwija przerwę do paska, żeby zajrzeć do treningu.
  final VoidCallback onMinimize;

  /// Pokazuje następne ćwiczenie, a przerwa trwa dalej na pasku.
  final VoidCallback onPeek;

  /// Kończy przerwę i przechodzi do następnej serii.
  final VoidCallback onDone;

  static const _extension = Duration(seconds: 30);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => Padding(
            padding: const EdgeInsets.all(screenPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: CircleButton(
                    icon: Icons.keyboard_arrow_down_rounded,
                    tooltip: tr('Zwiń przerwę', 'Minimize rest'),
                    onPressed: onMinimize,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  controller.isFinished
                      ? tr('Koniec przerwy', 'Rest is over')
                      : title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall,
                ),
                if (savedSet case final savedSet?)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      tr('Zapisano: $savedSet', 'Saved: $savedSet'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                Expanded(child: _ring(theme)),
                _buttons(),
                const SizedBox(height: 20),
                _targetCard(theme),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _ring(ThemeData theme) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: LayoutBuilder(
      builder: (_, box) => Center(
        child: CountdownRing(
          // Po przerwie pełny pomarańczowy krąg, widoczny kątem oka.
          fractionLeft: controller.isFinished ? 1 : controller.fractionLeft,
          color: controller.isFinished ? theme.colorScheme.primary : null,
          size: min(300, min(box.maxWidth, box.maxHeight)),
          child: Text(
            formatClock(controller.remaining),
            style: theme.textTheme.displayLarge,
          ),
        ),
      ),
    ),
  );

  Widget _buttons() => controller.isFinished
      ? FilledButton(onPressed: onDone, child: Text(tr('Dalej', 'Continue')))
      : Row(
          spacing: 12,
          children: [
            Expanded(
              child: FilledButton.tonal(
                onPressed: () => controller.extend(_extension),
                child: const Text('+ 30 s'),
              ),
            ),
            Expanded(
              child: FilledButton.tonal(
                onPressed: onDone,
                child: Text(tr('Pomiń', 'Skip')),
              ),
            ),
          ],
        );

  Widget _targetCard(ThemeData theme) {
    final styles = theme.textTheme;
    final colors = theme.colorScheme;
    return Card(
      child: InkWell(
        onTap: onPeek,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 14, 14),
          child: Row(
            spacing: 12,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      target.label,
                      style: styles.labelMedium?.copyWith(
                        color: colors.tertiary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      target.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: styles.titleLarge,
                    ),
                    Text(
                      target.subtitle,
                      style: styles.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 30,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
