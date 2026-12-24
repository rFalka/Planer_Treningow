import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../widgets/option_card.dart';
import '../widgets/option_sheet.dart';
import 'special_kind.dart';

/// Menu technik specjalistycznych; `null` oznacza rezygnację.
Future<SpecialKind?> showSpecialMenu(BuildContext context) => showOptionSheet(
  context,
  (context) => OptionList(
    title: tr('Techniki specjalistyczne', 'Specialist techniques'),
    children: [
      for (final kind in SpecialKind.values)
        OptionCard(
          icon: kind.icon,
          title: kind.label,
          description: kind.description,
          onTap: () => Navigator.of(context).pop(kind),
        ),
    ],
  ),
);
