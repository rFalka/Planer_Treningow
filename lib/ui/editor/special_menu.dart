import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../widgets/tile_description.dart';
import 'special_kind.dart';

/// Menu technik specjalistycznych; `null` oznacza rezygnację.
Future<SpecialKind?> showSpecialMenu(BuildContext context) =>
    showModalBottomSheet<SpecialKind>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) {
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        return ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                tr('Techniki specjalistyczne', 'Specialist techniques'),
                style: theme.textTheme.titleLarge,
              ),
            ),
            for (final kind in SpecialKind.values)
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                leading: CircleAvatar(
                  backgroundColor: colors.surfaceContainerHighest,
                  foregroundColor: colors.onSurface,
                  child: Icon(kind.icon),
                ),
                title: Text(kind.label),
                subtitle: TileDescription(kind.description),
                onTap: () => Navigator.of(context).pop(kind),
              ),
          ],
        );
      },
    );
