import 'package:material_ui/material_ui.dart';

import '../../domain/comeback.dart';
import '../../domain/formatting.dart';
import '../../domain/language.dart';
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
    title: tr(
      'Lżejszy tydzień do ${formatShortDate(until)}',
      'Deload week until ${formatShortDate(until)}',
    ),
    text: tr(
      'Mniej serii, RIR o 2 wyżej, bez izolacji.',
      'Fewer sets, RIR 2 higher, no isolation.',
    ),
    action: onEnd == null
        ? null
        : TextButton(onPressed: onEnd, child: Text(tr('Zakończ', 'End'))),
  );
}

/// Informacja, że trwa deload rozpisany w planie.
class DeloadNote extends StatelessWidget {
  const DeloadNote({super.key});

  @override
  Widget build(BuildContext context) => InfoNote(
    icon: Icons.spa_outlined,
    title: tr('Deload z planu', 'Planned deload'),
    text: tr(
      'Trening jest celowo lżejszy. Progresja czeka do następnego bloku.',
      'This workout is lighter on purpose. Progression waits until the next '
          'block.',
    ),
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
      TaperPhase.taper => tr('Taper przed testem', 'Taper before the test'),
      TaperPhase.finalDays => tr(
        'Ostatnie dni przed testem',
        'Last days before the test',
      ),
      TaperPhase.testDay => tr('Dzień testu', 'Test day'),
    },
    text: switch (phase) {
      TaperPhase.taper => tr(
        'Mniej serii, te same powtórzenia i RIR, bez izolacji.',
        'Fewer sets, same reps and RIR, no isolation.',
      ),
      TaperPhase.finalDays => tr(
        'Najlepiej odpocznij. Jeśli trenujesz, to bardzo lekko: najwyżej 2 '
            'serie z RIR o 2 wyżej.',
        'Rest if you can. If you train, keep it very light: at '
            'most 2 sets with RIR 2 higher.',
      ),
      TaperPhase.testDay => tr(
        'Test zaczyna się z karty testu na liście treningów.',
        'Start the test from its card on the workout list.',
      ),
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
    title: tr(
      'Powrót po przerwie: −${formatPercent(comeback.reductionAt(now))}%',
      'Back after a break: '
          '−${formatPercent(comeback.reductionAt(now))}%',
    ),
    text: [
      if (comeback.weeks > 1)
        tr(
          'Tydzień ${comeback.weekAt(now)} z ${comeback.weeks} z lżejszymi '
              'ciężarami.',
          'Week ${comeback.weekAt(now)} of ${comeback.weeks} with '
              'lighter weights.',
        )
      else
        tr('Tydzień z lżejszymi ciężarami.', 'A week with lighter weights.'),
      if (hasFewerSets)
        tr(
          'W pierwszym tygodniu także mniej serii.',
          'Fewer sets in the first week too.',
        ),
      tr(
        'Progresja czeka do pełnych ciężarów.',
        'Progression waits until you are back at full weights.',
      ),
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
    this.isActionBelow = false,
  });

  final IconData icon;
  final String title;
  final String text;
  final Widget? action;

  /// Czy przycisk stoi pod tekstem, a nie obok. Długa nazwa obok ścisnęłaby
  /// tekst w wąski słupek.
  final bool isActionBelow;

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
                  spacing: 4,
                  children: [
                    Text(title, style: theme.textTheme.titleMedium),
                    Text(
                      text,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    if (isActionBelow) ?action,
                  ],
                ),
              ),
              if (!isActionBelow) ?action,
            ],
          ),
        ),
      ),
    );
  }
}
