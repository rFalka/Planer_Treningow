import 'package:material_ui/material_ui.dart';

/// Kształt piramidy: słupek na serię, tym wyższy, im większy jej ciężar.
///
/// W kreatorze wyróżnia top set, a w trakcie treningu bieżącą serię
/// ([current]); wcześniejsze mają kolor tego, co już zrobione.
class PyramidShape extends StatelessWidget {
  const PyramidShape(
    this.shares, {
    super.key,
    required this.topIndex,
    this.current,
    this.height = 44,
  });

  /// Udział ciężaru top setu w kolejnych seriach; `null`, gdy go jeszcze nie
  /// wpisano.
  final List<double?> shares;
  final int topIndex;
  final int? current;
  final double height;

  /// Najniższy słupek też ma być widać.
  static const _lowest = 0.12;

  Color _colorOf(ColorScheme colors, int index) {
    if (shares[index] == null) return colors.surfaceContainerHighest;
    if (current case final current? when index < current) {
      return colors.secondary;
    }
    return index == (current ?? topIndex)
        ? colors.primary
        : colors.primary.withValues(alpha: 0.35);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: height < 40 || shares.length > 10 ? 3 : 6,
          children: [
            for (final (index, share) in shares.indexed)
              Expanded(
                child: FractionallySizedBox(
                  heightFactor: (share ?? _lowest).clamp(_lowest, 1),
                  alignment: Alignment.bottomCenter,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: _colorOf(colors, index),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
