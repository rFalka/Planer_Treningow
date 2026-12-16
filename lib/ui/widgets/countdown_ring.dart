import 'package:material_ui/material_ui.dart';

/// Krąg pokazujący, ile czasu zostało, z treścią w środku.
class CountdownRing extends StatelessWidget {
  const CountdownRing({
    super.key,
    required this.fractionLeft,
    required this.size,
    required this.child,
    this.color,
  });

  /// Od 1 (początek) do 0 (koniec).
  final double fractionLeft;
  final double size;
  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final stroke = size * 0.072;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CircularProgressIndicator(
              value: fractionLeft,
              strokeWidth: stroke,
              strokeAlign: CircularProgressIndicator.strokeAlignInside,
              strokeCap: StrokeCap.round,
              color: color ?? colors.secondary,
              backgroundColor: colors.surfaceContainerHighest,
            ),
          ),
          Padding(
            padding: EdgeInsets.all(stroke * 1.6),
            child: FittedBox(fit: BoxFit.scaleDown, child: child),
          ),
        ],
      ),
    );
  }
}
