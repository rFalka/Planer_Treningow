import 'package:material_ui/material_ui.dart';

import '../../domain/comeback.dart';
import '../../domain/formatting.dart';
import '../../domain/strength_test.dart';
import '../formatting.dart';

/// Informacja, że trwa lżejszy tydzień, z przyciskiem zakończenia.
class LighterWeekNote extends StatelessWidget {
  const LighterWeekNote({super.key, required this.until, this.onEnd});

  /// Koniec lżejszego tygodnia.
  final DateTime until;

  /// Kończy lżejszy tydzień wcześniej; bez niego przycisku nie ma.
  final VoidCallback? onEnd;

  @override
  Widget build(BuildContext context) => InfoNote(
    icon: Icons.spa_outlined,
    title: 'Lżejszy tydzień do ${formatShortDate(until)}',
    text: 'Mniej serii, RIR o 2 wyżej, bez izolacji.',
    action: onEnd == null
        ? null
        : TextButton(onPressed: onEnd, child: const Text('Zakończ')),
  );
}

/// Informacja o taperze przed testem w podglądzie treningu.
class TaperNote extends StatelessWidget {
  const TaperNote({super.key, required this.phase});

  final TaperPhase phase;

  @override
  Widget build(BuildContext context) => InfoNote(
    icon: Icons.flag_outlined,
    title: switch (phase) {
      TaperPhase.taper => 'Taper przed testem',
      TaperPhase.finalDays => 'Ostatnie dni przed testem',
      TaperPhase.testDay => 'Dzień testu',
    },
    text: switch (phase) {
      TaperPhase.taper =>
        'Mniej serii, te same powtórzenia i RIR, bez izolacji.',
      TaperPhase.finalDays =>
        'Najlepiej odpocznij. Jeśli trenujesz, to bardzo lekko: najwyżej 2 '
            'serie z RIR o 2 wyżej.',
      TaperPhase.testDay =>
        'Test zaczyna się z karty testu na liście treningów.',
    },
  );
}

/// Informacja o uldze po przerwie w podglądzie treningu.
class ComebackNote extends StatelessWidget {
  const ComebackNote({
    super.key,
    required this.comeback,
    required this.now,
    required this.hasFewerSets,
  });

  final Comeback comeback;
  final DateTime now;
  final bool hasFewerSets;

  @override
  Widget build(BuildContext context) => InfoNote(
    icon: Icons.replay_rounded,
    title: 'Powrót po przerwie: −${formatPercent(comeback.reductionAt(now))}%',
    text: [
      if (comeback.weeks > 1)
        'Tydzień ${comeback.weekAt(now)} z ${comeback.weeks} z lżejszymi '
            'ciężarami.'
      else
        'Tydzień z lżejszymi ciężarami.',
      if (hasFewerSets) 'W pierwszym tygodniu także mniej serii.',
      'Progresja czeka do pełnych ciężarów.',
    ].join(' '),
  );
}

/// Karta z ikoną, tytułem, krótkim opisem i opcjonalnym przyciskiem.
class InfoNote extends StatelessWidget {
  const InfoNote({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    this.action,
  });

  final IconData icon;
  final String title;
  final String text;
  final Widget? action;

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
              Icon(icon, color: colors.secondary),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(title, style: theme.textTheme.titleMedium),
                    Text(
                      text,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              ?action,
            ],
          ),
        ),
      ),
    );
  }
}
