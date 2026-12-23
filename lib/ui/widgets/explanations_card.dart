import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';

/// Tytuł i wyjaśnienie jednego wskaźnika.
typedef Explanation = (String title, String text);

/// Skąd biorą się liczby i na ile można im wierzyć.
class ExplanationsCard extends StatelessWidget {
  const ExplanationsCard(this.items, {super.key});

  final List<Explanation> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: ExpansionTile(
        shape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        title: Text(
          tr('Jak to liczymy', 'How we work it out'),
          style: theme.textTheme.titleMedium,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (title, text) in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3,
                children: [
                  Text(title, style: theme.textTheme.titleSmall),
                  Text(
                    text,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Objaśnienia wskaźników tętna.
List<Explanation> get heartRateExplanations => [
  (
    tr('Spadek tętna', 'Heart rate drop'),
    tr(
      'Różnica między średnią z ostatnich 5 s interwału a średnią z 5 s po '
          'minucie przerwy (po 30 s, gdy przerwy są krótsze) i po 2 min, gdy '
          'jest na to czas. Większy spadek zwykle idzie w parze z lepszą '
          'formą, po 2 min pewniej niż po minucie. Zależy też od '
          'intensywności, długości wysiłku i temperatury, a przy '
          'przetrenowaniu tętno również spada szybciej, więc porównuj tylko '
          'ten sam protokół i nie patrz na samą tę liczbę.',
      'The difference between the average of the last 5 s of an interval '
          'and the average of 5 s after a minute of recovery (after 30 s '
          'when the recoveries are shorter) and after 2 min when there is '
          'time for it. A bigger drop usually goes with better fitness, more '
          'reliably after 2 min than after one. It also depends on the '
          'intensity, the length of the work and the temperature, and with '
          'overreaching the heart rate falls faster too, so compare only the '
          'same protocol and do not look at this number alone.',
    ),
  ),
  (
    tr('Dryf tętna', 'Cardiac drift'),
    tr(
      'O ile rośnie tętno przy tej samej pracy. W ciągłym wysiłku od 20 min '
          'to druga połowa do pierwszej, licząc od 10. minuty, o ile był '
          'równy. W trzech i więcej równych interwałach to końcówka '
          'ostatniego do końcówki drugiego. Skala 5 i 10% pochodzi '
          'z praktyki trenerskiej i dotyczy ciągłego wysiłku.',
      'How much the heart rate rises at the same work. In continuous work '
          'of 20 min or more it is the second half against the first, from '
          'minute 10, as long as it was steady. In three or more equal '
          'intervals it is the end of the last one against the end of the '
          'second. The 5 and 10% scale comes from coaching practice and '
          'applies to continuous work.',
    ),
  ),
  (
    tr('Powyżej 90%', 'Above 90%'),
    tr(
      'Czas blisko tętna maksymalnego, ważny w interwałach VO2max. Tętno '
          'dogania wysiłek z opóźnieniem, więc w krótkich odcinkach pokazuje '
          'mniej, niż naprawdę pracował organizm. W badaniu z interwałami '
          '4 × 4 min najwięcej zyskały osoby, które ćwiczyły powyżej 92% '
          'maksymalnego.',
      'Time close to the maximum heart rate, important in VO2max '
          'intervals. The heart rate lags behind the effort, so in short '
          'intervals it shows less than the body really worked. In a study '
          'of 4 × 4 min intervals the people who trained above 92% of the '
          'maximum gained the most.',
    ),
  ),
  (
    'TRIMP',
    tr(
      'Sposób Edwardsa: minuty w Z1 razy 1, w Z2 razy 2 i tak do Z5 razy 5. '
          'Strefy są tu zawsze od 50, 60, 70, 80 i 90% tętna maksymalnego, '
          'nawet gdy zegarek ma inne. Mnożniki są umowne, więc patrz na '
          'zmiany z tygodnia na tydzień, a nie na samą liczbę.',
      'Edwards’ method: minutes in Z1 times 1, in Z2 times 2 and so on up '
          'to Z5 times 5. The zones here always start at 50, 60, 70, 80 and '
          '90% of the maximum heart rate, even when the watch has others. '
          'The multipliers are arbitrary, so look at the changes from week '
          'to week rather than the number itself.',
    ),
  ),
  (
    tr('Dokładność', 'Accuracy'),
    tr(
      'Pas na klatce mierzy pewniej niż zegarek na nadgarstku, który '
          'w interwałach i przy machaniu rękami potrafi gubić puls.',
      'A chest strap is more reliable than a watch on the wrist, which can '
          'lose the pulse in intervals and with arm movement.',
    ),
  ),
];
