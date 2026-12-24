import 'package:material_ui/material_ui.dart';

import '../../domain/endurance_protocol.dart';
import '../../domain/language.dart';
import '../../domain/protocol_template.dart';
import '../formatting.dart';
import '../widgets/protocol_overview.dart';
import '../widgets/segmented_pills.dart';

/// Pyta, jaki element dodać do części głównej: pusty układ albo gotowy
/// protokół z badania. `null`, gdy użytkownik zamknął okno.
Future<ProtocolTemplate?> chooseTemplate(BuildContext context) =>
    showModalBottomSheet<ProtocolTemplate>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => const _TemplateSheet(),
    );

class _TemplateSheet extends StatefulWidget {
  const _TemplateSheet();

  @override
  State<_TemplateSheet> createState() => _TemplateSheetState();
}

class _TemplateSheetState extends State<_TemplateSheet> {
  bool _showsStudied = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final templates = _showsStudied
        ? ProtocolTemplate.studied
        : ProtocolTemplate.layouts;
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Text(
            tr('Element części głównej', 'Main part element'),
            style: theme.textTheme.titleLarge,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: SegmentedPills(
            labels: [tr('Układy', 'Layouts'), tr('Z badań', 'From studies')],
            selected: _showsStudied ? 1 : 0,
            onSelected: (index) => setState(() => _showsStudied = index == 1),
          ),
        ),
        if (_showsStudied)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              tr(
                'Gotowe protokoły z badań. Strefy są przybliżone, a po dodaniu '
                    'wszystko da się zmienić.',
                'Ready-made protocols from studies. The zones are approximate '
                    'and you can change everything once added.',
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        for (final template in templates) _tile(theme, template),
      ],
    );
  }

  Widget _tile(ThemeData theme, ProtocolTemplate template) {
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).pop(template),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: [
              Text(template.name, style: theme.textTheme.titleMedium),
              Text(
                keepUnits(template.example),
                style: theme.textTheme.bodyMedium,
              ),
              ProtocolStrip(
                steps: [
                  for (final part in template.parts)
                    ...part.steps(StepRole.work),
                ],
              ),
              if (template.hint case final hint?) Text(hint, style: muted),
            ],
          ),
        ),
      ),
    );
  }
}
