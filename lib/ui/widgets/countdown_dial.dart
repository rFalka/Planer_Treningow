import 'package:material_ui/material_ui.dart';

import '../countdown_controller.dart';
import '../formatting.dart';

/// Duża tarcza do ćwiczeń na czas: start, pauza i powrót do początku.
class CountdownDial extends StatefulWidget {
  const CountdownDial({super.key, required this.duration});

  final Duration duration;

  @override
  State<CountdownDial> createState() => _CountdownDialState();
}

class _CountdownDialState extends State<CountdownDial> {
  late final _controller = CountdownController(widget.duration);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => Column(
        spacing: 16,
        children: [
          SizedBox.square(
            dimension: 200,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: _controller.fractionLeft,
                  strokeWidth: 10,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                ),
                Center(
                  child: Text(
                    _controller.isFinished
                        ? 'Gotowe'
                        : formatClock(_controller.remaining),
                    style: theme.textTheme.displayMedium?.copyWith(
                      // Cyfry stałej szerokości, żeby czas nie drgał.
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 12,
            children: [
              FilledButton.icon(
                onPressed: _controller.isRunning
                    ? _controller.pause
                    : _controller.start,
                icon: Icon(
                  _controller.isRunning ? Icons.pause : Icons.play_arrow,
                ),
                label: Text(_mainActionLabel),
              ),
              if (!_controller.isUntouched && !_controller.isFinished)
                OutlinedButton(
                  onPressed: _controller.reset,
                  child: const Text('Od nowa'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String get _mainActionLabel {
    if (_controller.isRunning) return 'Pauza';
    if (_controller.isFinished) return 'Jeszcze raz';
    return _controller.isUntouched ? 'Odliczaj' : 'Wznów';
  }
}
