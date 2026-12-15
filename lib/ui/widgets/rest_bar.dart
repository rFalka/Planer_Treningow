import 'package:material_ui/material_ui.dart';

import '../../domain/formatting.dart';
import '../countdown_controller.dart';
import '../formatting.dart';

/// Pasek przerwy na dole ekranu treningu.
///
/// Należy do ekranu, a nie do strony ćwiczenia, więc przerwa odlicza się dalej
/// po przejściu do innego ćwiczenia. Tego wymagają superserie.
class RestBar extends StatefulWidget {
  const RestBar({super.key, required this.rest});

  /// Przerwa bieżącego ćwiczenia; `null`, gdy plan jej nie przewiduje.
  final Duration? rest;

  @override
  State<RestBar> createState() => _RestBarState();
}

class _RestBarState extends State<RestBar> {
  /// Trwająca lub właśnie zakończona przerwa.
  CountdownController? _controller;

  void _start(Duration rest) {
    _controller?.dispose();
    setState(() => _controller = CountdownController(rest)..start());
  }

  void _skip() {
    _controller?.dispose();
    setState(() => _controller = null);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) return _idle(label: 'Przerwa');
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => controller.isFinished
          ? _idle(label: 'Koniec przerwy. Następna')
          : _running(context, controller),
    );
  }

  Widget _idle({required String label}) {
    final rest = widget.rest;
    if (rest == null) return const SizedBox.shrink();
    return _Bar(
      content: Text('$label: ${formatDuration(rest)}'),
      action: FilledButton.tonalIcon(
        onPressed: () => _start(rest),
        icon: const Icon(Icons.timer_outlined),
        label: const Text('Start'),
      ),
    );
  }

  Widget _running(BuildContext context, CountdownController controller) {
    return _Bar(
      progress: controller.fractionLeft,
      content: Text(
        formatClock(controller.remaining),
        style: Theme.of(context).textTheme.headlineMedium
            ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
      ),
      action: TextButton(onPressed: _skip, child: const Text('Pomiń')),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.content, required this.action, this.progress});

  final Widget content;
  final Widget action;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: progress == null
          ? colors.surfaceContainer
          : colors.primaryContainer,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LinearProgressIndicator(
            value: progress ?? 0,
            backgroundColor: Colors.transparent,
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                spacing: 12,
                children: [
                  Expanded(child: content),
                  action,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
