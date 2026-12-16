import 'package:material_ui/material_ui.dart';

import '../countdown_controller.dart';
import '../formatting.dart';
import 'countdown_ring.dart';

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
    final styles = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => Column(
        spacing: 24,
        children: [
          CountdownRing(
            fractionLeft: _controller.fractionLeft,
            size: 240,
            child: Text(
              _controller.isFinished
                  ? 'Gotowe'
                  : formatClock(_controller.remaining),
              style: styles.displayLarge,
            ),
          ),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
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
