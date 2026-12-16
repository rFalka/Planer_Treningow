import 'package:material_ui/material_ui.dart';

/// Okrągły przycisk z samą ikoną: zamknięcie, powrót, dodanie.
class CircleButton extends StatelessWidget {
  const CircleButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 44,
    this.color,
    this.background,
  });

  final IconData icon;

  /// Podpis dla czytnika ekranu i po najechaniu myszą.
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;
  final Color? color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      iconSize: size / 2,
      style: IconButton.styleFrom(
        fixedSize: Size.square(size),
        minimumSize: Size.square(size),
        padding: EdgeInsets.zero,
        backgroundColor: background ?? colors.surfaceContainer,
        disabledBackgroundColor: colors.surfaceContainer,
        foregroundColor: color ?? colors.onSurface,
      ),
      icon: Icon(icon),
    );
  }
}
