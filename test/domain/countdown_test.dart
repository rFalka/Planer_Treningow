import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/countdown.dart';
import 'package:planer_treningow/domain/errors.dart';

void main() {
  late DateTime now;
  late Countdown countdown;

  void wait(int seconds) => now = now.add(Duration(seconds: seconds));

  setUp(() {
    now = DateTime(2026, 12, 15, 18);
    countdown = Countdown(const Duration(seconds: 60), now: () => now);
  });

  test('przed startem stoi na pełnym czasie', () {
    wait(10);
    expect(countdown.remaining, const Duration(seconds: 60));
    expect(countdown.isRunning, isFalse);
    expect(countdown.isUntouched, isTrue);
    expect(countdown.fractionLeft, 1);
  });

  test('po starcie odlicza według zegara', () {
    countdown.start();
    wait(15);
    expect(countdown.remaining, const Duration(seconds: 45));
    expect(countdown.isRunning, isTrue);
    expect(countdown.fractionLeft, 0.75);
  });

  test('pauza zatrzymuje czas, a start go wznawia', () {
    countdown.start();
    wait(20);
    countdown.pause();
    wait(100);
    expect(countdown.remaining, const Duration(seconds: 40));
    expect(countdown.isUntouched, isFalse);

    countdown.start();
    wait(10);
    expect(countdown.remaining, const Duration(seconds: 30));
  });

  test('kończy się na zerze, także po długim wstrzymaniu aplikacji', () {
    countdown.start();
    wait(3600);
    expect(countdown.remaining, Duration.zero);
    expect(countdown.isFinished, isTrue);
    expect(countdown.isRunning, isFalse);
  });

  test('przedłużenie dodaje czas w trakcie i po pauzie', () {
    countdown.start();
    wait(30);
    countdown.extend(const Duration(seconds: 30));
    expect(countdown.remaining, const Duration(seconds: 60));
    expect(countdown.total, const Duration(seconds: 90));

    countdown.pause();
    countdown.extend(const Duration(seconds: 10));
    expect(countdown.remaining, const Duration(seconds: 70));
  });

  test('zakończonego odliczania nie da się przedłużyć', () {
    countdown.start();
    wait(60);
    countdown.extend(const Duration(seconds: 30));
    expect(countdown.isFinished, isTrue);
    expect(
      () => countdown.extend(Duration.zero),
      throwsA(isA<ValidationException>()),
    );
  });

  test('drugi start w trakcie niczego nie zmienia', () {
    countdown.start();
    wait(10);
    countdown.start();
    wait(10);
    expect(countdown.remaining, const Duration(seconds: 40));
  });

  test('start po zakończeniu zaczyna od nowa', () {
    countdown.start();
    wait(61);
    countdown.start();
    expect(countdown.remaining, const Duration(seconds: 60));
    expect(countdown.isRunning, isTrue);
  });

  test('reset przywraca pełny czas', () {
    countdown.start();
    wait(30);
    countdown.reset();
    expect(countdown.isUntouched, isTrue);
    expect(countdown.remaining, const Duration(seconds: 60));
  });

  test('cofnięcie zegara nie wydłuża odliczania', () {
    countdown.start();
    wait(-300);
    expect(countdown.remaining, const Duration(seconds: 60));
  });

  test('odrzuca czas zerowy i ujemny', () {
    expect(() => Countdown(Duration.zero), throwsA(isA<ValidationException>()));
    expect(
      () => Countdown(const Duration(seconds: -5)),
      throwsA(isA<ValidationException>()),
    );
  });

  group('przygotowanie przed ćwiczeniem', () {
    setUp(() {
      countdown = Countdown(
        const Duration(seconds: 30),
        preparation: const Duration(seconds: 10),
        now: () => now,
      );
    });

    test('idzie przed właściwym czasem, którego nie skraca', () {
      expect(countdown.isPreparing, isFalse);
      countdown.start();
      wait(4);
      expect(countdown.isPreparing, isTrue);
      expect(countdown.preparationLeft, const Duration(seconds: 6));
      expect(countdown.preparationFractionLeft, 0.6);
      expect(countdown.remaining, const Duration(seconds: 30));
      expect(countdown.fractionLeft, 1);

      wait(6);
      expect(countdown.isPreparing, isFalse);
      expect(countdown.remaining, const Duration(seconds: 30));
      wait(12);
      expect(countdown.remaining, const Duration(seconds: 18));
      wait(18);
      expect(countdown.isFinished, isTrue);
    });

    test('pauza w przygotowaniu nie zaczyna ćwiczenia', () {
      countdown.start();
      wait(4);
      countdown.pause();
      wait(100);
      expect(countdown.isPreparing, isTrue);
      expect(countdown.preparationLeft, const Duration(seconds: 6));
    });

    test('pominięcie od razu zaczyna ćwiczenie', () {
      countdown.start();
      wait(4);
      countdown.skipPreparation();
      expect(countdown.isPreparing, isFalse);
      wait(5);
      expect(countdown.remaining, const Duration(seconds: 25));

      countdown.skipPreparation();
      expect(countdown.remaining, const Duration(seconds: 25));
    });

    test('następna runda też zaczyna się od przygotowania', () {
      countdown.start();
      wait(40);
      countdown.start();
      expect(countdown.isPreparing, isTrue);
      expect(countdown.preparationLeft, const Duration(seconds: 10));
    });

    test('zmienia się tylko przed startem', () {
      countdown.preparation = const Duration(seconds: 5);
      countdown.start();
      countdown.preparation = const Duration(seconds: 60);
      expect(countdown.preparation, const Duration(seconds: 5));
    });

    test('odrzuca czas ujemny', () {
      expect(
        () => countdown.preparation = const Duration(seconds: -1),
        throwsA(isA<ValidationException>()),
      );
    });
  });
}
