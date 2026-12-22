import 'package:material_ui/material_ui.dart';

import '../../domain/formatting.dart';
import '../../domain/plates.dart';

/// Jedna strona sztangi z talerzami, w kolorach jak na zawodach.
class LoadedBarView extends StatelessWidget {
  const LoadedBarView(this.bar, {super.key});

  final LoadedBar bar;

  static const _height = 124.0;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // Rysunek powtarza to, co obok jest napisane.
    return ExcludeSemantics(
      child: SizedBox(
        height: _height,
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            // Gryf przez całą szerokość karty.
            Container(
              height: 12,
              decoration: BoxDecoration(
                color: colors.outline,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 26, right: 18),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  spacing: 3,
                  children: [
                    // Kołnierz, o który opiera się pierwszy talerz.
                    Container(
                      width: 10,
                      height: 32,
                      decoration: BoxDecoration(
                        color: colors.outline,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    for (final plate in bar.platesPerSide) _Plate(plate),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Plate extends StatelessWidget {
  const _Plate(this.kilograms);

  final double kilograms;

  @override
  Widget build(BuildContext context) {
    final (color, height) = _look(kilograms);
    final ink = ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? Colors.white
        : Colors.black;
    return Container(
      width: 30,
      height: height,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
        // Biały talerz na jasnym tle byłby niewidoczny.
        border: Border.all(color: Colors.black26),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          formatWeight(kilograms),
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: ink, fontWeight: .w700),
        ),
      ),
    );
  }

  /// Kolory talerzy zawodniczych; im cięższy talerz, tym wyższy.
  static (Color, double) _look(double kilograms) => switch (kilograms) {
    >= 25 => (const Color(0xFFD33A2F), 120),
    >= 20 => (const Color(0xFF2B62C4), 112),
    >= 15 => (const Color(0xFFF2C230), 98),
    >= 10 => (const Color(0xFF2F8F4E), 84),
    >= 5 => (const Color(0xFFF4F4F2), 66),
    >= 2.5 => (const Color(0xFF3A3A3C), 54),
    _ => (const Color(0xFFB9BDC4), 44),
  };
}
