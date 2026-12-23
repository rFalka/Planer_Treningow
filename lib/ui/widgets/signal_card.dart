import 'dart:async';

import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/app_settings.dart';
import '../../domain/assistant_signals.dart';
import '../../domain/errors.dart';
import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../formatting.dart';
import '../settings_controller.dart';

/// Sygnały asystenta jednego rodzaju na podsumowaniu, np. zastój w dwóch
/// ćwiczeniach, z przyciskiem zmiany poprawki RIR, gdy sygnał ją proponuje.
class SignalCard extends StatelessWidget {
  const SignalCard(this.signals, {super.key, this.isReadOnly = false})
    : assert(signals.length > 0, 'Karta potrzebuje sygnału.');

  /// Sygnały tego samego rodzaju.
  final List<AssistantSignal> signals;

  /// Czy ukryć przycisk zmiany ustawień. U trenera dotyczyłby jego własnej
  /// aplikacji, a nie telefonu podopiecznego.
  final bool isReadOnly;

  static IconData _icon(SignalKind kind) => switch (kind) {
    SignalKind.plateau => Icons.trending_flat_rounded,
    SignalKind.decline => Icons.trending_down_rounded,
    SignalKind.calibration => Icons.tune_rounded,
    SignalKind.comeback => Icons.replay_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final controller = isReadOnly ? null : SettingsScope.maybeOf(context);
    final settings = controller?.current;
    final kind = signals.first.kind;
    final correction = signals
        .map((signal) => signal.suggestedCorrection)
        .nonNulls
        .firstOrNull;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Row(
              spacing: 8,
              children: [
                Icon(_icon(kind), color: colors.primary, size: 22),
                Text(kind.label, style: theme.textTheme.titleMedium),
              ],
            ),
            for (final signal in signals)
              Text(signal.message, style: theme.textTheme.bodyMedium),
            if (controller != null && settings != null && correction != null)
              if (settings.reserveCorrection == correction)
                Text(
                  tr(
                    'Poprawka RIR: +${formatWeight(correction)}.',
                    'RIR adjustment: +${formatWeight(correction)}.',
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                )
              else
                OutlinedButton(
                  onPressed: () => unawaited(
                    _change(
                      context,
                      () => controller.change(
                        settings.withReserveCorrection(correction),
                      ),
                      tr(
                        'Poprawka RIR: +${formatWeight(correction)}',
                        'RIR adjustment: +${formatWeight(correction)}',
                      ),
                    ),
                  ),
                  child: Text(
                    tr(
                      'Ustaw poprawkę +${formatWeight(correction)}',
                      'Set the adjustment to +${formatWeight(correction)}',
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

/// Przycisk lżejszego tygodnia pod sygnałami zastoju i spadku, a gdy już
/// trwa, data końca.
class LighterWeekAction extends StatelessWidget {
  const LighterWeekAction({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final controller = SettingsScope.maybeOf(context);
    final settings = controller?.current;
    if (controller == null || settings == null) return const SizedBox.shrink();
    final now = clock.now();
    if (settings.isLighterWeek(now)) {
      return Text(
        tr(
          'Lżejszy tydzień trwa do '
              '${formatShortDate(settings.lighterWeekUntil!)}.',
          'The deload week lasts until '
              '${formatShortDate(settings.lighterWeekUntil!)}.',
        ),
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      );
    }
    final until = now.add(AppSettings.lighterWeekLength);
    return FilledButton.tonal(
      onPressed: () => unawaited(
        _change(
          context,
          () => controller.change(settings.withLighterWeekFrom(now)),
          tr(
            'Lżejszy tydzień do ${formatShortDate(until)}',
            'Deload week until ${formatShortDate(until)}',
          ),
        ),
      ),
      child: Text(tr('Zacznij lżejszy tydzień', 'Start a deload week')),
    );
  }
}

/// Zmienia ustawienia i mówi o tym na dole ekranu.
Future<void> _change(
  BuildContext context,
  Future<void> Function() action,
  String done,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    messenger.showSnackBar(SnackBar(content: Text(done)));
  } on AppException catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(error.message)));
  }
}
