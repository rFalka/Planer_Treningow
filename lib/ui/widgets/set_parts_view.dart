import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../formatting.dart';
import '../set_parts_controller.dart';
import 'countdown_ring.dart';

/// Krąg serii klastra albo rest-pause: cel następnej części, a po niej krótka
/// przerwa. Po ostatniej części znika, bo zostaje już tylko wpisanie wyniku.
class SetPartsView extends StatelessWidget {
  const SetPartsView(this.controller, {super.key});

  final SetPartsController controller;

  static const _size = 220.0;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => controller.isFinished
        ? const SizedBox.shrink()
        : Column(spacing: 16, children: [_ring(context), _progress(context)]),
  );

  Widget _ring(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final technique = controller.technique;
    final next = controller.done;
    final name = technique.partName(next);
    final goal = technique.partGoal(next);
    final caption = theme.textTheme.titleMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final pause = controller.pause;
    if (pause == null) {
      return CountdownRing(
        fractionLeft: 1,
        size: _size,
        color: colors.primary,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            Text(name, style: caption),
            // Długi cel, np. „12–15 powt.”, nie zmniejsza nazwy nad sobą.
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _size * 0.72),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(goal, style: theme.textTheme.displaySmall),
              ),
            ),
          ],
        ),
      );
    }
    return CountdownRing(
      fractionLeft: pause.fractionLeft,
      size: _size,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          Text(
            formatClock(pause.remaining),
            style: theme.textTheme.displayLarge,
          ),
          Text(
            tr('potem ${name.toLowerCase()}', 'then ${name.toLowerCase()}'),
            style: caption,
          ),
          Text(goal, style: theme.textTheme.titleMedium),
        ],
      ),
    );
  }

  /// Jeden odcinek na część: zrobione i bieżąca w kolorze.
  Widget _progress(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final total = controller.total;
    return Semantics(
      label: tr(
        'Zrobione części: ${controller.done} z $total',
        'Parts done: ${controller.done} of $total',
      ),
      child: SizedBox(
        width: _size,
        child: Row(
          spacing: 4,
          children: [
            for (var index = 0; index < total; index++)
              Expanded(
                child: Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: index < controller.done
                        ? colors.primary
                        : index == controller.done
                        ? colors.secondary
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

/// Przyciski serii klastra albo rest-pause w miejscu „Zapisz serię”, dopóki
/// są jeszcze części do zrobienia.
class SetPartsActions extends StatelessWidget {
  const SetPartsActions(this.controller, {super.key});

  final SetPartsController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final technique = controller.technique;
      final name = technique.partName(controller.done);
      final hasStarted = controller.done > 0;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (controller.pause == null)
            FilledButton(
              onPressed: controller.finishPart,
              style: _style,
              child: Text(tr('$name zrobiona', '$name done')),
            )
          else
            FilledButton.tonal(
              onPressed: controller.skipPause,
              style: _style,
              child: Text(tr('Zacznij teraz', 'Start now')),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (hasStarted)
                TextButton(
                  onPressed: controller.undo,
                  child: Text(tr('Cofnij', 'Undo')),
                ),
              TextButton(
                onPressed: controller.stop,
                child: Text(
                  hasStarted
                      ? tr('Zakończ serię', 'End the set')
                      : tr('Bez zegara', 'Without the timer'),
                ),
              ),
            ],
          ),
        ],
      );
    },
  );

  static final _style = FilledButton.styleFrom(minimumSize: const Size(64, 58));
}
