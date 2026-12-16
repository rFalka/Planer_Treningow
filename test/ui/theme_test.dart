import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/ui/theme.dart';

/// Kontrast według WCAG: od 1 (brak) do 21 (czarny na białym).
double _contrast(Color a, Color b) {
  final lights = [a.computeLuminance(), b.computeLuminance()]..sort();
  return (lights.last + 0.05) / (lights.first + 0.05);
}

void main() {
  for (final brightness in Brightness.values) {
    test('tekst jest czytelny w motywie ${brightness.name}', () {
      final theme = buildTheme(brightness);
      final colors = theme.colorScheme;
      final pairs = {
        'przycisk główny': (colors.onPrimary, colors.primary),
        'pasek trwającej przerwy': (colors.onSecondary, colors.secondary),
        'przycisk przerwy': (
          colors.onSecondaryContainer,
          colors.secondaryContainer,
        ),
        'przycisk tekstowy': (colors.tertiary, colors.surface),
        'usuwanie': (colors.error, colors.surfaceContainerHighest),
        'opis na karcie': (colors.onSurfaceVariant, colors.surfaceContainer),
        'opis na tle': (colors.onSurfaceVariant, colors.surface),
        'cofnięcie w komunikacie': (
          colors.inversePrimary,
          colors.inverseSurface,
        ),
        for (final phase in WorkoutPhase.values)
          phase.label: (phaseColor(colors, phase), colors.surfaceContainer),
      };
      pairs.forEach((name, pair) {
        // 4,5 to próg WCAG AA dla zwykłego tekstu.
        expect(
          _contrast(pair.$1, pair.$2),
          greaterThanOrEqualTo(4.5),
          reason: name,
        );
      });
    });
  }
}
