import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/ui/palette.dart';
import 'package:planer_treningow/ui/theme.dart';

void main() {
  for (final style in AppStyle.values) {
    test('motyw ${style.label} jest czytelny z każdym kolorem', () {
      for (final accent in AccentColor.values) {
        final colors = buildColors(style, actions: accent, timer: accent);
        final texts = {
          'tekst': (colors.onSurface, colors.surfaceContainerHighest),
          'opis na karcie': (colors.onSurfaceVariant, colors.surfaceContainer),
          'opis na tle': (colors.onSurfaceVariant, colors.surface),
          'przycisk główny': (colors.onPrimary, colors.primary),
          'przycisk dodatkowy': (
            colors.onSecondaryContainer,
            colors.secondaryContainer,
          ),
          'przycisk tekstowy na tle': (colors.tertiary, colors.surface),
          'przycisk tekstowy na karcie': (
            colors.tertiary,
            colors.surfaceContainer,
          ),
          'wybrana pozycja': (colors.onSurface, colors.surfaceBright),
          'pasek przerwy': (colors.onSecondary, colors.secondary),
          'usuwanie': (colors.error, colors.surfaceContainerHighest),
          'komunikat': (colors.onInverseSurface, colors.inverseSurface),
          'cofnięcie w komunikacie': (
            colors.inversePrimary,
            colors.inverseSurface,
          ),
          for (final phase in WorkoutPhase.values)
            phase.label: (phaseColor(colors, phase), colors.surfaceContainer),
        };
        texts.forEach((name, pair) {
          // 4,5 to próg WCAG AA dla zwykłego tekstu.
          expect(
            contrast(pair.$1, pair.$2),
            greaterThanOrEqualTo(4.5),
            reason: '${accent.label}: $name',
          );
        });
        // 3 to próg dla grafiki, np. kręgu odliczania.
        expect(
          contrast(colors.secondary, colors.surface),
          greaterThanOrEqualTo(3),
          reason: accent.label,
        );
      }
    });
  }

  test('przycisk z obwódką ma czytelny napis', () {
    for (final style in AppStyle.values) {
      for (final accent in AccentColor.values) {
        final theme = buildTheme(style, actions: accent);
        expect(
          contrast(
            theme.outlinedButtonTheme.style!.foregroundColor!.resolve({})!,
            theme.colorScheme.surfaceContainer,
          ),
          greaterThanOrEqualTo(4.5),
          reason: '${style.label}: ${accent.label}',
        );
      }
    }
  });

  test('kolejne odcienie widać na karcie i różnią się równo', () {
    for (final style in AppStyle.values) {
      for (final accent in AccentColor.values) {
        final colors = buildColors(style, actions: accent);
        final card = colors.surfaceContainer;
        final contrasts = [
          for (final shade in shadesOf(colors.tertiary, on: card, count: 5))
            contrast(shade, card),
        ];
        final reason = '${style.label}: ${accent.label}';
        expect(contrasts, hasLength(5));
        expect(contrasts.first, greaterThanOrEqualTo(2), reason: reason);
        expect(contrasts.last, greaterThanOrEqualTo(8), reason: reason);
        final growth = [
          for (var index = 1; index < contrasts.length; index++)
            contrasts[index] / contrasts[index - 1],
        ];
        // Odcienie idą co setną część drogi, więc nie są całkiem równe.
        for (final one in growth) {
          expect(
            one,
            closeTo(growth.reduce((a, b) => a + b) / 4, 0.1),
            reason: reason,
          );
        }
      }
    }
    expect(shadesOf(Colors.black, on: Colors.white, count: 1), [Colors.black]);
  });

  test('czytelny kolor zostaje bez zmian', () {
    const blue = Color(0xFF0B63CE);
    expect(readable(blue, backgrounds: [Colors.white], minimum: 4.5), blue);
  });
}
