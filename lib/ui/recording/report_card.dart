import 'package:material_ui/material_ui.dart';

import 'report.dart';

/// Raport jako obraz do wysłania.
///
/// Ma zawsze tę samą szerokość i jest gęstszy niż ekrany aplikacji, bo
/// komunikatory zmniejszają wysokie obrazy i drobny tekst przestaje być
/// czytelny.
class ReportCard extends StatelessWidget {
  const ReportCard(this.report, {super.key});

  static const width = 400.0;

  final Report report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    return Container(
      width: width,
      color: colors.surfaceContainer,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            spacing: 12,
            children: [
              Expanded(
                child: Text(report.title, style: theme.textTheme.headlineSmall),
              ),
              if (report.date case final date?) Text(date, style: muted),
            ],
          ),
          if (report.comment.isNotEmpty)
            Text(report.comment, style: theme.textTheme.bodyMedium),
          ...report.parts,
          Text(
            [
              if (report.author.isNotEmpty) report.author,
              'Planer Treningów',
            ].join(' · '),
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
