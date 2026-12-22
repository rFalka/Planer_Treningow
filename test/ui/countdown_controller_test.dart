import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/ui/countdown_controller.dart';
import 'package:planer_treningow/ui/formatting.dart';

void main() {
  testWidgets('odświeża słuchaczy do końca odliczania', (tester) async {
    final controller = CountdownController(const Duration(seconds: 3));
    addTearDown(controller.dispose);
    final shown = <String>{};
    controller.addListener(() => shown.add(formatClock(controller.remaining)));

    controller.start();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 2));

    expect(shown, ['0:03', '0:02', '0:01', '0:00']);
    expect(controller.isFinished, isTrue);
  });

  testWidgets('na koniec gra sygnał, dokładnie raz', (tester) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('planer_treningow/signal'),
      (call) async {
        calls.add(call.method);
        return null;
      },
    );
    final controller = CountdownController(const Duration(seconds: 3));
    addTearDown(controller.dispose);
    controller
      ..start()
      ..extend(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 4));
    expect(calls, isEmpty);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
    expect(calls, ['end']);
  });

  testWidgets('przygotowanie gra trzy ostatnie sekundy, start i koniec', (
    tester,
  ) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('planer_treningow/signal'),
      (call) async {
        calls.add(call.method);
        return null;
      },
    );
    final controller = CountdownController(
      const Duration(seconds: 2),
      preparation: const Duration(seconds: 5),
    );
    addTearDown(controller.dispose);
    controller.start();
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(calls, ['tick', 'tick', 'tick', 'start', 'end']);
  });

  testWidgets('pominięte przygotowanie nie gra startu', (tester) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('planer_treningow/signal'),
      (call) async {
        calls.add(call.method);
        return null;
      },
    );
    final controller = CountdownController(
      const Duration(seconds: 2),
      preparation: const Duration(seconds: 10),
    );
    addTearDown(controller.dispose);
    controller.start();
    await tester.pump(const Duration(seconds: 1));
    controller.skipPreparation();
    await tester.pump(const Duration(seconds: 1));
    expect(calls, isEmpty);
    await tester.pump(const Duration(seconds: 2));
    expect(calls, ['end']);
  });

  testWidgets('pauza zatrzymuje odświeżanie', (tester) async {
    final controller = CountdownController(const Duration(seconds: 10));
    addTearDown(controller.dispose);
    controller.start();
    await tester.pump(const Duration(seconds: 4));
    controller.pause();

    var refreshes = 0;
    controller.addListener(() => refreshes++);
    await tester.pump(const Duration(seconds: 30));

    expect(refreshes, 0);
    expect(controller.remaining, const Duration(seconds: 6));
  });

  test('czas na tarczy zaokrągla się w górę', () {
    expect(formatClock(const Duration(minutes: 6)), '6:00');
    expect(formatClock(const Duration(milliseconds: 64100)), '1:05');
    expect(formatClock(const Duration(milliseconds: 1)), '0:01');
    expect(formatClock(Duration.zero), '0:00');
  });

  test('data ma polski zapis', () {
    expect(formatDateTime(DateTime(2026, 2, 3, 8, 5)), '03.02.2026, 8:05');
  });
}
