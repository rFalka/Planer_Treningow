import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../countdown_controller.dart';
import '../formatting.dart';
import '../theme.dart';

/// Zwinięta przerwa: pasek na dole treningu, który po dotknięciu wraca na
/// cały ekran.
class RestBar extends StatelessWidget {
  const RestBar({
    super.key,
    required this.controller,
    required this.onExpand,
    required this.onClose,
  });

  final CountdownController controller;
  final VoidCallback onExpand;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final isFinished = controller.isFinished;
        final foreground = isFinished ? colors.onPrimary : colors.onSecondary;
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            screenPadding,
            8,
            screenPadding,
            0,
          ),
          child: Material(
            color: isFinished ? colors.primary : colors.secondary,
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: Tooltip(
              message: tr('Pokaż przerwę', 'Show rest'),
              child: InkWell(
                onTap: onExpand,
                child: Padding(
                  padding: const EdgeInsets.only(left: 22, right: 8),
                  child: Row(
                    spacing: 10,
                    children: [
                      Expanded(
                        child: Text(
                          isFinished
                              ? tr('Koniec przerwy', 'Rest is over')
                              : formatClock(controller.remaining),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: foreground,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: onClose,
                        style: TextButton.styleFrom(
                          foregroundColor: foreground,
                          minimumSize: const Size(64, 52),
                        ),
                        child: Text(isFinished ? 'OK' : tr('Pomiń', 'Skip')),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
