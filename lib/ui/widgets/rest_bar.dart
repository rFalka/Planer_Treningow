import 'package:material_ui/material_ui.dart';

import '../../domain/formatting.dart';
import '../countdown_controller.dart';
import '../formatting.dart';

/// Pasek przerwy na dole ekranu treningu.
///
/// Należy do ekranu, a nie do strony ćwiczenia, więc przerwa odlicza się dalej
/// po przejściu do innego ćwiczenia. Tego wymagają superserie.
class RestBar extends StatefulWidget {
  const RestBar({super.key, required this.rest, this.sideRest = Duration.zero});

  /// Przerwa po serii bieżącego ćwiczenia; zero, gdy plan jej nie przewiduje.
  final Duration rest;

  /// Przerwa przy zmianie strony; zero, gdy ćwiczenie jej nie ma.
  final Duration sideRest;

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
    if (controller == null) return _idle(finished: false);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => controller.isFinished
          ? _idle(finished: true)
          : _running(context, controller),
    );
  }

  Widget _idle({required bool finished}) {
    final hasRest = widget.rest > Duration.zero;
    final hasSideRest = widget.sideRest > Duration.zero;
    if (!hasRest && !hasSideRest) return const SizedBox.shrink();
    if (!hasSideRest) {
      final label = finished ? 'Koniec przerwy. Następna' : 'Przerwa';
      return _Bar(
        content: Text('$label: ${formatDuration(widget.rest)}'),
        action: _startButton('Start', widget.rest),
      );
    }
    return _Bar(
      content: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 4,
          children: [
            Text(finished ? 'Koniec przerwy. Następna:' : 'Przerwa:'),
            Row(
              spacing: 12,
              children: [
                Expanded(
                  child: _startButton(
                    'Zmiana strony ${formatDuration(widget.sideRest)}',
                    widget.sideRest,
                  ),
                ),
                if (hasRest)
                  Expanded(
                    child: _startButton(
                      'Po serii ${formatDuration(widget.rest)}',
                      widget.rest,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _startButton(String label, Duration rest) => FilledButton.tonalIcon(
    onPressed: () => _start(rest),
    // Dwa przyciski obok siebie mają mniej miejsca na napis.
    style: widget.sideRest > Duration.zero
        ? FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8),
          )
        : null,
    icon: const Icon(Icons.timer_outlined),
    label: Text(label, textAlign: TextAlign.center),
  );

  Widget _running(BuildContext context, CountdownController controller) {
    final theme = Theme.of(context);
    final foreground = theme.colorScheme.onSecondary;
    return _Bar(
      progress: controller.fractionLeft,
      content: Text(
        formatClock(controller.remaining),
        style: theme.textTheme.headlineMedium?.copyWith(
          color: foreground,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      action: TextButton(
        onPressed: _skip,
        style: TextButton.styleFrom(foregroundColor: foreground),
        child: const Text('Pomiń'),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.content, this.action, this.progress});

  final Widget content;
  final Widget? action;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: progress == null ? colors.surfaceContainer : colors.secondary,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LinearProgressIndicator(
            value: progress ?? 0,
            color: colors.primary,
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
                  ?action,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
