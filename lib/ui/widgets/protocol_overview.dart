import 'package:material_ui/material_ui.dart';

import '../../domain/endurance_protocol.dart';
import '../../domain/intensity.dart';
import '../../domain/intensity_targets.dart';
import '../../domain/language.dart';
import '../formatting.dart';

/// Intensywność z tym, co mają pokazać zegarek i sprzęt, np. „Z4 · 152–171
/// ud./min” albo „90% FTP · 225 W”; `null`, gdy plan jej nie podaje.
String? describeIntensity(Intensity? intensity, IntensityTargets targets) =>
    intensity == null
    ? null
    : [intensity.label, ?targets.describe(intensity)].map(noBreak).join(' · ');

/// Części protokołu, jedna pod drugą, z łącznym czasem.
class ProtocolOverview extends StatelessWidget {
  const ProtocolOverview(this.protocol, {super.key});

  final EnduranceProtocol protocol;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final rows = [
      if (protocol.warmUp.isNotEmpty)
        (StepRole.warmUp.label, formatParts(protocol.warmUp), false),
      (tr('Część główna', 'Main part'), protocol.summary, true),
      if (protocol.coolDown.isNotEmpty)
        (StepRole.coolDown.label, formatParts(protocol.coolDown), false),
      (tr('Razem', 'Total'), protocol.total, false),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        for (final (name, text, isMain) in rows)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(name, style: muted),
              Text(
                keepUnits(text),
                style: isMain
                    ? theme.textTheme.titleMedium
                    : theme.textTheme.bodyLarge,
              ),
            ],
          ),
      ],
    );
  }
}

/// Odcinki protokołu jako pasek: szerokość to czas, wysokość intensywność,
/// a kolor rola i to, czy odcinek już minął.
class ProtocolStrip extends StatelessWidget {
  const ProtocolStrip({super.key, required this.steps, this.index});

  final List<ProtocolStep> steps;

  /// Bieżący odcinek; `null` na podglądzie, na którym nic jeszcze nie trwa.
  final int? index;

  static const _height = 22.0;

  /// Ten sam kolor, który ma tarcza w tym odcinku.
  static Color _colorOf(ColorScheme colors, ProtocolStep step) =>
      step.role == StepRole.work ? colors.primary : colors.secondary;

  static int _weight(ProtocolStep step) {
    // Kilometr trwa mniej więcej 5 minut.
    final seconds =
        step.length.duration?.inSeconds ?? step.length.meters! * 3 ~/ 10;
    return seconds < 1 ? 1 : seconds;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final gap = steps.length > 40 ? 0.5 : 2.0;
    return ExcludeSemantics(
      child: SizedBox(
        height: _height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (position, step) in steps.indexed)
              Expanded(
                flex: _weight(step),
                child: Container(
                  height: _height * step.level / 5,
                  margin: EdgeInsets.symmetric(horizontal: gap / 2),
                  decoration: BoxDecoration(
                    color: switch (index) {
                      null => _colorOf(colors, step),
                      final index when position > index =>
                        colors.surfaceContainerHighest,
                      final index => _colorOf(
                        colors,
                        step,
                      ).withValues(alpha: position < index ? 0.4 : 1),
                    },
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
