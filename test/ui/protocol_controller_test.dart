import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/protocol_run.dart';
import 'package:planer_treningow/ui/protocol_controller.dart';

import '../endurance.dart';

void main() {
  testWidgets('dźwięk mówi, czy zaczyna się mocniejszy, czy lżejszy odcinek', (
    tester,
  ) async {
    final signals = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('planer_treningow/signal'),
      (call) async {
        signals.add(call.method);
        return null;
      },
    );
    final controller = ProtocolController(
      ProtocolRun(
        protocol(
          '2 × (1 min Z3 + 1 min Z5 + 1 min Z4), 1 min Z1',
          warmUp: '',
          coolDown: '',
        ).steps,
        startedAt: clock.now(),
      ),
    );
    addTearDown(controller.dispose);
    final changes = <String>[];
    while (!controller.run.isFinished) {
      signals.clear();
      controller.skip();
      await tester.pump(const Duration(seconds: 1));
      changes.add('${controller.run.current?.intensity} ${signals.single}');
    }
    expect(changes, [
      'Z5 start',
      'Z4 end',
      'Z1 end',
      // Po przerwie zawsze zaczyna się wysiłek, choćby lżejszy od poprzedniego.
      'Z3 start',
      'Z5 start',
      'Z4 end',
      'null end',
    ]);
  });
}
