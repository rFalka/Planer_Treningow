import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Pasek na dole kreatora: główne dodawanie, druga możliwość i usunięcie
/// wszystkiego.
class EditorActions extends StatelessWidget {
  const EditorActions({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    minimum: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 16),
    child: Row(spacing: 10, children: children),
  );
}

/// Przycisk z ikoną, który dzieli szerokość paska z innymi.
class EditorAction extends StatelessWidget {
  const EditorAction({
    super.key,
    required this.icon,
    required this.label,
    required this.description,
    required this.onPressed,
    this.isMain = false,
  });

  final IconData icon;
  final String label;

  /// Pełny opis dla czytnika ekranu i po najechaniu myszą.
  final String description;
  final VoidCallback onPressed;
  final bool isMain;

  @override
  Widget build(BuildContext context) {
    final style = FilledButton.styleFrom(
      minimumSize: const Size(64, 56),
      padding: const EdgeInsets.symmetric(horizontal: 12),
    );
    final child = FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(spacing: 6, children: [Icon(icon, size: 22), Text(label)]),
    );
    return Expanded(
      child: Tooltip(
        message: description,
        child: isMain
            ? FilledButton(onPressed: onPressed, style: style, child: child)
            : FilledButton.tonal(
                onPressed: onPressed,
                style: style,
                child: child,
              ),
      ),
    );
  }
}
