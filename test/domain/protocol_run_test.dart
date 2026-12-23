import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/endurance_protocol.dart';
import 'package:planer_treningow/domain/protocol_notation.dart';
import 'package:planer_treningow/domain/protocol_run.dart';

final _start = DateTime(2026, 12, 23, 18);

DateTime _at(int seconds) => _start.add(Duration(seconds: seconds));

EnduranceProtocol _protocol({
  String warmUp = '1 min Z1',
  String main = '2 × 30 s, 20 s Z1',
  String coolDown = '',
}) => EnduranceProtocol(
  warmUp: parseProtocolParts(warmUp),
  main: parseProtocolParts(main, isMain: true),
  coolDown: parseProtocolParts(coolDown),
);

ProtocolRun _run([EnduranceProtocol? protocol]) =>
    ProtocolRun((protocol ?? _protocol()).steps, startedAt: _start);

/// Odcinki jako (numer, początek, czas) w sekundach.
List<(int, int, int)> _laps(ProtocolRun run) => [
  for (final lap in run.laps)
    (lap.step, lap.start.inSeconds, lap.duration.inSeconds),
];

void main() {
  test('odcinki zmieniają się same, dokładnie co do sekundy', () {
    final run = _run();
    expect(run.remainingAt(_at(10)), const Duration(seconds: 50));
    expect(run.advance(_at(59)), isFalse);
    expect(run.advance(_at(61)), isTrue);
    expect(run.current?.role, StepRole.work);
    // Sekunda spóźnienia ekranu nie wydłuża następnego odcinka.
    expect(run.remainingAt(_at(61)), const Duration(seconds: 29));
    expect(run.next?.role, StepRole.recovery);
  });

  test('po powrocie do aplikacji dogania wszystko, co minęło', () {
    final run = _run();
    run.advance(_at(115));
    expect(run.index, 3);
    expect(run.remainingAt(_at(115)), const Duration(seconds: 25));
    expect(_laps(run), [(0, 0, 60), (1, 60, 30), (2, 90, 20)]);
    run.advance(_at(4000));
    expect(run.isFinished, isTrue);
    expect(run.current, isNull);
    expect(_laps(run).last, (3, 110, 30));
  });

  test('pauza zatrzymuje odcinek, a następne przesuwa', () {
    final run = _run();
    run.pause(_at(20));
    expect(run.isPaused, isTrue);
    expect(run.advance(_at(300)), isFalse);
    expect(run.remainingAt(_at(300)), const Duration(seconds: 40));
    run.resume(_at(120));
    expect(run.remainingAt(_at(130)), const Duration(seconds: 30));
    run.advance(_at(161));
    // Początek liczy się z pauzą, a czas odcinka bez niej.
    expect(_laps(run), [(0, 0, 60)]);
    expect(run.stepStartedAt, _at(160));
    // Druga pauza w tym samym odcinku dodaje się do pierwszej.
    run
      ..pause(_at(165))
      ..resume(_at(170))
      ..pause(_at(175))
      ..resume(_at(185));
    expect(run.remainingAt(_at(185)), const Duration(seconds: 20));
  });

  test('odcinek można pominąć, także w pauzie', () {
    final run = _run();
    run.skip(_at(15));
    expect(_laps(run), [(0, 0, 15)]);
    expect(run.remainingAt(_at(15)), const Duration(seconds: 30));
    run
      ..pause(_at(20))
      ..skip(_at(60));
    expect(run.isPaused, isFalse);
    expect(_laps(run).last, (1, 15, 5));
    expect(run.current?.role, StepRole.recovery);
    // Od razu pominięty odcinek nie zostawia pustego wpisu.
    run.skip(_at(60));
    expect(run.laps, hasLength(2));
    expect(run.current?.interval, 2);
  });

  test('pominięcie w chwili zmiany nie zabiera następnego odcinka', () {
    final run = _run()..skip(_at(60));
    expect(run.current?.role, StepRole.work);
    expect(run.elapsedAt(_at(60)), Duration.zero);
    expect(_laps(run), [(0, 0, 60)]);
  });

  test('odcinek na dystans kończy dopiero dotknięcie', () {
    final run = _run(_protocol(warmUp: '', main: '2 × 800 m, 1 min'));
    expect(run.remainingAt(_at(5)), isNull);
    expect(run.advance(_at(10000)), isFalse);
    run.skip(_at(200));
    run.advance(_at(261));
    expect(run.index, 2);
    run.skip(_at(470));
    expect(run.isFinished, isTrue);
    expect(_laps(run), [(0, 0, 200), (1, 200, 60), (2, 260, 210)]);
  });

  test('do końca zostaje czas odcinków na czas i droga pozostałych', () {
    final run = _run(_protocol(warmUp: '1 min', main: '2 × 800 m, 30 s'));
    expect(run.leftAt(_at(20)), (
      time: const Duration(seconds: 70),
      meters: 1600,
    ));
    run.advance(_at(60));
    // W odcinku na dystans czas nie ucieka, bo nie wiadomo, ile potrwa.
    expect(run.leftAt(_at(90)), (
      time: const Duration(seconds: 30),
      meters: 1600,
    ));
    run.skip(_at(200));
    expect(run.leftAt(_at(210)), (
      time: const Duration(seconds: 20),
      meters: 800,
    ));
    run.finish(_at(215));
    expect(run.leftAt(_at(300)), (time: Duration.zero, meters: 0));
  });

  test('„wstecz” zaczyna odcinek od nowa albo wraca do poprzedniego', () {
    final run = _run()..advance(_at(70));
    run.back(_at(75));
    expect(run.index, 1);
    expect(run.remainingAt(_at(75)), const Duration(seconds: 30));
    // Tuż po początku odcinka wraca do poprzedniego i usuwa jego wpis.
    run.back(_at(77));
    expect(run.index, 0);
    expect(run.laps, isEmpty);
    expect(run.remainingAt(_at(77)), const Duration(minutes: 1));
    // Przed pierwszy odcinek nie ma dokąd.
    run.back(_at(78));
    expect(run.index, 0);
  });

  test('„wstecz” w pauzie zostawia pauzę', () {
    final run = _run()
      ..advance(_at(70))
      ..pause(_at(80))
      ..back(_at(90));
    expect(run.isPaused, isTrue);
    expect(run.remainingAt(_at(200)), const Duration(seconds: 30));
    run.resume(_at(200));
    expect(run.remainingAt(_at(210)), const Duration(seconds: 20));
  });

  test('wcześniejszy koniec zapisuje przerwany odcinek', () {
    final run = _run()..finish(_at(75));
    expect(run.isFinished, isTrue);
    expect(_laps(run), [(0, 0, 60), (1, 60, 15)]);
    // Po zakończeniu nic już nie zmienia wyniku.
    run
      ..skip(_at(80))
      ..pause(_at(80))
      ..back(_at(80))
      ..finish(_at(90));
    expect(_laps(run), hasLength(2));
    expect(run.isPaused, isFalse);
  });

  test('cofnięty zegar nie daje ujemnego czasu', () {
    final run = _run();
    expect(run.elapsedAt(_at(-100)), Duration.zero);
    run
      ..pause(_at(10))
      ..resume(_at(-50));
    expect(run.elapsedAt(_at(20)), const Duration(seconds: 20));
  });

  test('odtworzony przebieg biegnie dalej', () {
    final run = _run()
      ..advance(_at(70))
      ..pause(_at(80))
      ..resume(_at(100));
    final restored = ProtocolRun.restored(
      run.steps,
      startedAt: run.startedAt,
      laps: run.laps,
      index: run.index,
      stepStartedAt: run.stepStartedAt,
      paused: run.paused,
      pausedAt: run.pausedAt,
    );
    expect(restored.remainingAt(_at(105)), run.remainingAt(_at(105)));
    restored.advance(_at(111));
    expect(_laps(restored), [(0, 0, 60), (1, 60, 30)]);
    // Bez początku odcinka to przebieg zakończony.
    final done = ProtocolRun.restored(
      run.steps,
      startedAt: run.startedAt,
      laps: run.laps,
    );
    expect(done.isFinished, isTrue);
  });
}
