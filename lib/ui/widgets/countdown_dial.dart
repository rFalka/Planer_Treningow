import 'package:material_ui/material_ui.dart';

import '../../domain/app_settings.dart';
import '../../domain/language.dart';
import '../countdown_controller.dart';
import '../formatting.dart';
import 'countdown_ring.dart';
import 'value_stepper.dart';

/// Duża tarcza do ćwiczeń na czas: przygotowanie, start, pauza i powrót do
/// początku.
class CountdownDial extends StatefulWidget {
  const CountdownDial({
    super.key,
    required this.duration,
    this.preparation = AppSettings.defaultPreparation,
    this.onPreparationChanged,
  });

  final Duration duration;

  /// Czas na wejście w pozycję przed startem.
  final Duration preparation;

  /// Wywoływane, gdy użytkownik zmieni przygotowanie, żeby je zapamiętać.
  final ValueChanged<Duration>? onPreparationChanged;

  @override
  State<CountdownDial> createState() => _CountdownDialState();
}

class _CountdownDialState extends State<CountdownDial> {
  late final _controller = CountdownController(
    widget.duration,
    preparation: widget.preparation,
  );

  @override
  void didUpdateWidget(CountdownDial old) {
    super.didUpdateWidget(old);
    // To samo ćwiczenie może być w treningu dwa razy: zmiana na jednym
    // ekranie dotyczy obu.
    if (old.preparation != widget.preparation) {
      _controller.preparation = widget.preparation;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _changePreparation(Duration preparation) {
    _controller.preparation = preparation;
    widget.onPreparationChanged?.call(preparation);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) => Column(
      spacing: 20,
      children: [
        _controller.isPreparing ? _preparationRing(context) : _ring(context),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: _buttons,
        ),
        // W trakcie odliczania zmiana przesunęłaby start.
        if (_controller.isUntouched || _controller.isFinished)
          _PreparationRow(
            _controller.preparation,
            onChanged: _changePreparation,
          ),
      ],
    ),
  );

  static const _size = 240.0;

  Widget _ring(BuildContext context) => CountdownRing(
    fractionLeft: _controller.fractionLeft,
    size: _size,
    child: Text(
      _controller.isFinished
          ? tr('Gotowe', 'Done')
          : formatClock(_controller.remaining),
      style: Theme.of(context).textTheme.displayLarge,
    ),
  );

  /// Inny kolor i podpis, żeby z daleka było widać, że to jeszcze nie
  /// ćwiczenie.
  Widget _preparationRing(BuildContext context) {
    final theme = Theme.of(context);
    return CountdownRing(
      fractionLeft: _controller.preparationFractionLeft,
      size: _size,
      color: theme.colorScheme.primary,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            tr('Przygotuj się', 'Get ready'),
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.tertiary,
            ),
          ),
          Text(
            '${(_controller.preparationLeft.inMilliseconds / 1000).ceil()}',
            style: theme.textTheme.displayLarge,
          ),
        ],
      ),
    );
  }

  List<Widget> get _buttons => [
    if (_controller.isPreparing)
      FilledButton.tonalIcon(
        onPressed: _controller.skipPreparation,
        icon: const Icon(Icons.play_arrow_rounded),
        label: Text(tr('Zacznij teraz', 'Start now')),
      )
    else
      FilledButton.tonalIcon(
        onPressed: _controller.isRunning
            ? _controller.pause
            : _controller.start,
        icon: Icon(
          _controller.isRunning
              ? Icons.pause_rounded
              : Icons.play_arrow_rounded,
        ),
        label: Text(_mainActionLabel),
      ),
    if (!_controller.isUntouched && !_controller.isFinished)
      FilledButton.tonal(
        onPressed: _controller.reset,
        child: Text(
          _controller.isPreparing
              ? tr('Anuluj', 'Cancel')
              : tr('Od nowa', 'Restart'),
        ),
      ),
  ];

  String get _mainActionLabel {
    if (_controller.isRunning) return tr('Pauza', 'Pause');
    if (_controller.isFinished) return tr('Jeszcze raz', 'Again');
    return _controller.isUntouched
        ? tr('Odliczaj', 'Start')
        : tr('Wznów', 'Resume');
  }
}

/// Ustawienie czasu na wejście w pozycję.
class _PreparationRow extends StatelessWidget {
  const _PreparationRow(this.preparation, {required this.onChanged});

  final Duration preparation;
  final ValueChanged<Duration> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final seconds = preparation.inSeconds;
    final value = seconds == 0 ? tr('brak', 'none') : '$seconds s';
    final label = tr('Przygotowanie', 'Get ready time');
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 14,
      children: [
        Flexible(
          child: Text(
            label,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        ValueStepper(
          value: value,
          semanticsLabel: '$label: $value',
          lessTooltip: tr('Krótsze przygotowanie', 'Less time to get ready'),
          moreTooltip: tr('Dłuższe przygotowanie', 'More time to get ready'),
          onLess: preparation > Duration.zero
              ? () => onChanged(preparation - AppSettings.preparationStep)
              : null,
          onMore: preparation < AppSettings.maxPreparation
              ? () => onChanged(preparation + AppSettings.preparationStep)
              : null,
        ),
      ],
    );
  }
}
