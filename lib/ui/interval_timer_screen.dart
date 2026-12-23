import 'dart:async';

import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/app_settings.dart';
import '../domain/endurance_protocol.dart';
import '../domain/formatting.dart';
import '../domain/language.dart';
import '../domain/protocol_run.dart';
import 'formatting.dart';
import 'protocol_controller.dart';
import 'screen_awake.dart';
import 'settings_controller.dart';
import 'theme.dart';
import 'widgets/circle_button.dart';
import 'widgets/grouped_card.dart';
import 'widgets/large_title_bar.dart';
import 'widgets/protocol_player.dart';

/// Minutnik interwałów bez planu i bez historii: praca, przerwa, rundy.
class IntervalTimerScreen extends StatefulWidget {
  const IntervalTimerScreen({super.key});

  @override
  State<IntervalTimerScreen> createState() => _IntervalTimerScreenState();
}

class _IntervalTimerScreenState extends State<IntervalTimerScreen> {
  Duration _preparation = AppSettings.defaultPreparation;
  Duration _work = const Duration(seconds: 30);
  Duration _rest = const Duration(seconds: 30);
  int _rounds = 8;
  ProtocolController? _controller;
  bool _keepsScreenOn = false;

  @override
  void dispose() {
    _controller?.dispose();
    if (_keepsScreenOn) unawaited(keepScreenOn(false));
    super.dispose();
  }

  /// Przygotowanie to zwykły odcinek przed pierwszą rundą, więc też można je
  /// pominąć.
  EnduranceProtocol get _protocol => EnduranceProtocol(
    warmUp: [
      if (_preparation > Duration.zero)
        ProtocolPart(lengths: [SegmentLength.time(_preparation)]),
    ],
    main: [
      ProtocolPart(
        lengths: [SegmentLength.time(_work)],
        repeats: _rounds,
        recovery: _rounds > 1 && _rest > Duration.zero
            ? (length: SegmentLength.time(_rest), intensity: null)
            : null,
      ),
    ],
  );

  void _keepAwake(bool keep) {
    final allowed = SettingsScope.read(context)?.keepScreenOn ?? true;
    final wanted = keep && allowed;
    if (wanted == _keepsScreenOn) return;
    _keepsScreenOn = wanted;
    unawaited(keepScreenOn(wanted));
  }

  void _start() {
    _controller?.dispose();
    final run = ProtocolRun(_protocol.steps, startedAt: clock.now());
    setState(() {
      _controller = ProtocolController(
        run,
        onProgress: () {
          if (!mounted) return;
          if (run.isFinished) _keepAwake(false);
          setState(() {});
        },
      );
    });
    _keepAwake(true);
  }

  void _stop() {
    _controller?.dispose();
    _keepAwake(false);
    setState(() => _controller = null);
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final isRunning = controller != null && !controller.run.isFinished;
    return Scaffold(
      appBar: LargeTitleBar(title: tr('Minutnik interwałów', 'Interval timer')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 24),
        children: [
          if (isRunning)
            ProtocolPlayer(
              controller: controller,
              warmUpLabel: tr('Przygotuj się', 'Get ready'),
            )
          else ...[
            if (controller != null) _done(context),
            _settings(),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(screenPadding),
        child: isRunning
            ? FilledButton.tonal(
                onPressed: _stop,
                style: FilledButton.styleFrom(minimumSize: const Size(64, 58)),
                child: Text(tr('Zatrzymaj', 'Stop')),
              )
            : FilledButton.icon(
                onPressed: _start,
                style: FilledButton.styleFrom(minimumSize: const Size(64, 58)),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(
                  controller == null
                      ? tr('Start', 'Start')
                      : tr('Jeszcze raz', 'Again'),
                ),
              ),
      ),
    );
  }

  Widget _done(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
      child: Row(
        spacing: 10,
        children: [
          Icon(Icons.check_circle_rounded, color: theme.colorScheme.secondary),
          Text(tr('Gotowe', 'Done'), style: theme.textTheme.titleLarge),
        ],
      ),
    );
  }

  Widget _settings() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 14,
    children: [
      GroupedCard(
        children: [
          _TimerRow(
            label: tr('Praca', 'Work'),
            value: formatClock(_work),
            onLess: _work > const Duration(seconds: 5)
                ? () => setState(() => _work = _shorter(_work))
                : null,
            onMore: _work < _longest
                ? () => setState(() => _work = _longer(_work))
                : null,
          ),
          _TimerRow(
            label: tr('Przerwa', 'Rest'),
            value: formatClock(_rest),
            onLess: _rest > Duration.zero
                ? () => setState(() => _rest = _shorter(_rest))
                : null,
            onMore: _rest < _longest
                ? () => setState(() => _rest = _longer(_rest))
                : null,
          ),
          _TimerRow(
            label: tr('Rundy', 'Rounds'),
            value: '$_rounds',
            onLess: _rounds > 1 ? () => setState(() => _rounds--) : null,
            onMore: _rounds < 99 ? () => setState(() => _rounds++) : null,
          ),
          _TimerRow(
            label: tr('Przygotowanie', 'Get ready time'),
            value: formatClock(_preparation),
            onLess: _preparation > Duration.zero
                ? () => setState(
                    () => _preparation -= AppSettings.preparationStep,
                  )
                : null,
            onMore: _preparation < AppSettings.maxPreparation
                ? () => setState(
                    () => _preparation += AppSettings.preparationStep,
                  )
                : null,
          ),
        ],
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(
          tr(
            'Razem ${formatDuration(_protocol.time)}. Trzy ostatnie sekundy '
                'i każda zmiana mają sygnał.',
            '${formatDuration(_protocol.time)} in total. The last three '
                'seconds and every change have a signal.',
          ),
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ),
    ],
  );

  static const _longest = Duration(minutes: 30);

  /// Im dłuższy czas, tym większy skok, żeby do 4 minut nie trzeba było
  /// klikać czterdzieści razy.
  static int _stepAbove(Duration time) => switch (time.inSeconds) {
    < 60 => 5,
    < 300 => 15,
    _ => 60,
  };

  static Duration _longer(Duration time) =>
      time + Duration(seconds: _stepAbove(time));

  static Duration _shorter(Duration time) =>
      time - Duration(seconds: _stepAbove(time - const Duration(seconds: 1)));
}

/// Wiersz minutnika: nazwa, wartość i przyciski.
class _TimerRow extends StatelessWidget {
  const _TimerRow({
    required this.label,
    required this.value,
    required this.onLess,
    required this.onMore,
  });

  final String label;
  final String value;
  final VoidCallback? onLess;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final background = theme.colorScheme.surfaceContainerHighest;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 12, 10),
      child: Row(
        spacing: 8,
        children: [
          Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
          CircleButton(
            icon: Icons.remove_rounded,
            tooltip: tr('$label: mniej', '$label: less'),
            background: background,
            onPressed: onLess,
          ),
          SizedBox(
            width: 76,
            child: Text(
              value,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
              semanticsLabel: '$label: $value',
            ),
          ),
          CircleButton(
            icon: Icons.add_rounded,
            tooltip: tr('$label: więcej', '$label: more'),
            background: background,
            onPressed: onMore,
          ),
        ],
      ),
    );
  }
}
