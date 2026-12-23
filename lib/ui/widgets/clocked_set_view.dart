import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/endurance_protocol.dart';
import '../../domain/language.dart';
import '../../domain/protocol_run.dart';
import '../../domain/technique/technique.dart';
import '../formatting.dart';
import '../protocol_controller.dart';
import 'countdown_ring.dart';
import 'preparation_row.dart';
import 'protocol_player.dart';

/// Seria, przez którą prowadzi zegar: EMOM albo powtórzenia na czas.
///
/// Po starcie nie trzeba dotykać telefonu: rundy zmieniają się same, z tymi
/// samymi sygnałami co interwały.
class ClockedSetView extends StatefulWidget {
  const ClockedSetView({
    super.key,
    required this.technique,
    required this.preparation,
    required this.onPreparationChanged,
    required this.onStopped,
  });

  final ClockedTechnique technique;

  /// Czas na wejście w pozycję przed pierwszą częścią.
  final Duration preparation;
  final ValueChanged<Duration> onPreparationChanged;

  /// Zegar zatrzymany przed końcem; dostaje liczbę części zrobionych do tej
  /// chwili.
  final ValueChanged<int> onStopped;

  @override
  State<ClockedSetView> createState() => _ClockedSetViewState();
}

class _ClockedSetViewState extends State<ClockedSetView> {
  ProtocolController? _controller;

  ClockedTechnique get _technique => widget.technique;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _start() {
    _controller?.dispose();
    final run = ProtocolRun(
      _technique.protocolAfter(widget.preparation).steps,
      startedAt: clock.now(),
    );
    setState(() {
      _controller = ProtocolController(
        run,
        onProgress: () {
          if (mounted) setState(() {});
        },
      );
    });
  }

  void _stop() {
    final run = _controller!.run;
    final done = run.steps
        .take(run.index)
        .where((step) => step.role == StepRole.work)
        .length;
    _controller!.dispose();
    setState(() => _controller = null);
    widget.onStopped(done);
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller != null && !controller.run.isFinished) {
      return Column(
        spacing: 14,
        children: [
          ProtocolPlayer(
            controller: controller,
            warmUpLabel: tr('Przygotuj się', 'Get ready'),
            workName: _technique.partName,
            workGoal: _technique.partGoal,
          ),
          FilledButton.tonal(
            onPressed: _stop,
            child: Text(tr('Zatrzymaj zegar', 'Stop the timer')),
          ),
        ],
      );
    }
    final isFinished = controller != null;
    return Column(
      spacing: 20,
      children: [
        CountdownRing(
          fractionLeft: isFinished ? 0 : 1,
          size: 240,
          child: Text(
            isFinished
                ? tr('Gotowe', 'Done')
                : formatClock(_technique.protocolAfter(Duration.zero).time),
            style: Theme.of(context).textTheme.displayLarge,
          ),
        ),
        FilledButton.tonalIcon(
          onPressed: _start,
          icon: const Icon(Icons.play_arrow_rounded),
          label: Text(
            isFinished ? tr('Jeszcze raz', 'Again') : tr('Odliczaj', 'Start'),
          ),
        ),
        PreparationRow(
          widget.preparation,
          onChanged: widget.onPreparationChanged,
        ),
      ],
    );
  }
}
