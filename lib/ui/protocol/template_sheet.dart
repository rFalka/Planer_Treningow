import 'package:material_ui/material_ui.dart';

import '../../domain/endurance_protocol.dart';
import '../../domain/language.dart';
import '../../domain/protocol_template.dart';
import '../formatting.dart';
import '../widgets/option_card.dart';
import '../widgets/option_sheet.dart';
import '../widgets/protocol_overview.dart';
import '../widgets/segmented_pills.dart';

/// Pyta, jaki element dodać do części głównej: pusty układ albo gotowy
/// protokół z badania. `null`, gdy użytkownik zamknął okno.
Future<ProtocolTemplate?> chooseTemplate(BuildContext context) =>
    showOptionSheet(context, (_) => const _TemplateSheet());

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
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final templates = _showsStudied
        ? ProtocolTemplate.studied
        : ProtocolTemplate.layouts;
    return OptionList(
      title: tr('Element części głównej', 'Main part element'),
      children: [
        SegmentedPills(
          labels: [tr('Układy', 'Layouts'), tr('Z badań', 'From studies')],
          selected: _showsStudied ? 1 : 0,
          onSelected: (index) => setState(() => _showsStudied = index == 1),
        ),
        if (_showsStudied)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              tr(
                'Gotowe protokoły z badań. Strefy są przybliżone, a po dodaniu '
                    'wszystko da się zmienić.',
                'Ready-made protocols from studies. The zones are approximate '
                    'and you can change everything once added.',
              ),
              style: muted,
            ),
          ),
        for (final template in templates)
          OptionCard(
            title: template.name,
            description: keepUnits(template.example),
            details: [
              ProtocolStrip(
                steps: [
                  for (final part in template.parts)
                    ...part.steps(StepRole.work),
                ],
              ),
              if (template.hint case final hint?) Text(hint, style: muted),
            ],
            onTap: () => Navigator.of(context).pop(template),
          ),
      ],
    );
  }
}
