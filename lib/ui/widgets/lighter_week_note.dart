import 'package:material_ui/material_ui.dart';

import '../formatting.dart';

/// Informacja, że trwa lżejszy tydzień, z przyciskiem zakończenia.
class LighterWeekNote extends StatelessWidget {
  const LighterWeekNote({super.key, required this.until, this.onEnd});

  /// Koniec lżejszego tygodnia.
  final DateTime until;

  /// Kończy lżejszy tydzień wcześniej; bez niego przycisku nie ma.
  final VoidCallback? onEnd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 8, 14),
          child: Row(
            spacing: 12,
            children: [
              Icon(Icons.spa_outlined, color: colors.secondary),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      'Lżejszy tydzień do ${formatShortDate(until)}',
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      'Mniej serii, RIR o 2 wyżej, bez izolacji.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (onEnd case final onEnd?)
                TextButton(onPressed: onEnd, child: const Text('Zakończ')),
            ],
          ),
        ),
      ),
    );
  }
}
