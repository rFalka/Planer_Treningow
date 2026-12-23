import 'package:material_ui/material_ui.dart';

import '../../domain/endurance_protocol.dart';
import '../../domain/formatting.dart';
import '../../domain/heart_rate_zones.dart';
import '../../domain/language.dart';
import '../formatting.dart';
import '../protocol_controller.dart';
import 'circle_button.dart';
import 'countdown_ring.dart';
import 'protocol_overview.dart';

/// Trwający protokół: bieżący odcinek na dużej tarczy, następny pod nią
/// i przyciski. Odcinki zmieniają się same, a na dystans po dotknięciu.
class ProtocolPlayer extends StatelessWidget {
  const ProtocolPlayer({
    super.key,
    required this.controller,
    this.zones,
    this.warmUpLabel,
    this.workName,
    this.workGoal,
  });

  final ProtocolController controller;

  /// Nazwa odcinków przed pierwszym wysiłkiem, gdy nie są rozgrzewką, np.
  /// „Przygotuj się” w minutniku.
  final String? warmUpLabel;

  /// Nazwa odcinka wysiłku o numerze (od zera), gdy nie jest interwałem, np.
  /// „Runda 3”.
  final String Function(int index)? workName;

  /// Co robi się w każdym odcinku wysiłku, np. „3 powt.”.
  final String? workGoal;

  /// Strefy tętna do zakresów przy intensywności; `null`, gdy ich nie podano.
  final HeartRateZones? zones;

  static const _ringSize = 252.0;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => switch (controller.run.current) {
      final step? => _running(context, step),
      null => const SizedBox.shrink(),
    },
  );

  Widget _running(BuildContext context, ProtocolStep step) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final run = controller.run;
    final muted = theme.textTheme.bodyLarge?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final left = run.leftAt(controller.now);
    return Column(
      spacing: 14,
      children: [
        Semantics(
          header: true,
          liveRegion: true,
          child: Text(
            _title(step),
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              color: step.role == StepRole.work ? colors.tertiary : null,
            ),
          ),
        ),
        _ring(theme, step),
        if (!step.length.isTimed)
          FilledButton(
            onPressed: controller.skip,
            style: FilledButton.styleFrom(minimumSize: const Size(220, 58)),
            child: Text(tr('Odcinek zrobiony', 'Interval done')),
          ),
        Text(
          switch (run.next) {
            final next? => tr(
              'Potem: ${_describe(next)}',
              'Next: ${_describe(next)}',
            ),
            null => tr('To ostatni odcinek', 'This is the last interval'),
          },
          textAlign: TextAlign.center,
          style: muted,
        ),
        _controls(colors),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            ProtocolStrip(steps: run.steps, index: run.index),
            Text(
              tr('Zostało ${_left(left)}', '${_left(left)} left'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Np. „Interwał 3 z 6”, a przy jednym odcinku samo „Wysiłek”.
  String _title(ProtocolStep step) {
    final total = controller.run.steps
        .where((step) => step.role == StepRole.work)
        .length;
    if (step.role != StepRole.work || total == 1) return _nameOf(step);
    final name =
        workName?.call(step.interval - 1) ??
        tr('Interwał ${step.interval}', 'Interval ${step.interval}');
    return tr('$name z $total', '$name of $total');
  }

  String _nameOf(ProtocolStep step) => switch (step.role) {
    StepRole.warmUp => warmUpLabel ?? step.role.label,
    StepRole.work => workName?.call(step.interval - 1) ?? step.role.label,
    _ => step.role.label,
  };

  Widget _ring(ThemeData theme, ProtocolStep step) {
    final colors = theme.colorScheme;
    final isPaused = controller.run.isPaused;
    final goal = step.role == StepRole.work ? workGoal : null;
    final intensity = goal ?? describeIntensity(step.intensity, zones);
    return CountdownRing(
      size: _ringSize,
      fractionLeft: controller.fractionLeft,
      color: isPaused
          ? colors.outline
          : step.role == StepRole.work
          ? colors.primary
          : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          if (!step.length.isTimed || isPaused)
            Text(
              isPaused ? tr('Pauza', 'Paused') : '${step.length}',
              style: theme.textTheme.titleLarge,
            ),
          Text(
            formatClock(
              controller.remaining ??
                  // Stoper pokazuje pełne sekundy, które już minęły.
                  Duration(seconds: controller.elapsed.inSeconds),
            ),
            style: theme.textTheme.displayLarge,
          ),
          if (intensity != null)
            Text(
              intensity,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
        ],
      ),
    );
  }

  Widget _controls(ColorScheme colors) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    spacing: 18,
    children: [
      CircleButton(
        icon: Icons.skip_previous_rounded,
        tooltip: tr('Od początku odcinka', 'Restart the interval'),
        size: 56,
        onPressed: controller.back,
      ),
      CircleButton(
        icon: controller.run.isPaused
            ? Icons.play_arrow_rounded
            : Icons.pause_rounded,
        tooltip: controller.run.isPaused
            ? tr('Wznów', 'Resume')
            : tr('Pauza', 'Pause'),
        size: 72,
        color: colors.onPrimary,
        background: colors.primary,
        onPressed: controller.togglePause,
      ),
      CircleButton(
        icon: Icons.skip_next_rounded,
        tooltip: tr('Następny odcinek', 'Next interval'),
        size: 56,
        onPressed: controller.skip,
      ),
    ],
  );

  /// Np. „przerwa 30 s”. Nazwany wysiłek obywa się bez czasu, bo „runda 2
  /// 1 min” trudno przeczytać.
  String _describe(ProtocolStep step) => [
    [
      _nameOf(step).toLowerCase(),
      if (step.role != StepRole.work || workName == null) '${step.length}',
    ].join(' '),
    ?describeIntensity(step.intensity, zones),
  ].map(noBreak).join(' · ');

  static String _left(({Duration time, int meters}) left) => [
    if (left.time > Duration.zero || left.meters == 0) formatClock(left.time),
    if (left.meters > 0) formatDistance(left.meters),
  ].join(' + ');
}
