import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/plan_json.dart';
import 'package:planer_treningow/data/plan_share.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/plan_block.dart';
import 'package:planer_treningow/domain/strength_test.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/training_plan.dart';
import 'package:planer_treningow/domain/training_week.dart';

final _sharedAt = DateTime(2026, 12, 20, 16, 45);

TrainingPlan _plan({
  String name = 'Siła i kondycja',
  PlanSource? source,
  bool assistantEnabled = true,
  List<TestDay> tests = const [],
}) => TrainingPlan(
  id: 'plan-1766233500000000',
  name: name,
  description: 'Blok 1, 6 tygodni',
  source: source,
  assistantEnabled: assistantEnabled,
  fixedTests: tests,
  workouts: [
    Workout(
      name: 'Poniedziałek',
      warmUp: [
        StrengthExercise(name: 'Scapula Pull-up', reps: IntRange.exactly(10)),
      ],
      mainExercises: [
        StrengthExercise(
          name: 'Weighted Pull-up',
          reps: IntRange(3, 5),
          sets: 5,
          tracksWeight: true,
          usesBodyweight: true,
          weightStepKg: 1.25,
          reserveTargets: const [2, 2, 2, 1, 1],
          notes: const ['Pełny zakres, łopatki w dół.'],
        ),
      ],
    ),
  ],
);

Matcher _fails(String text) => throwsA(
  isA<StorageException>().having(
    (error) => error.message,
    'message',
    contains(text),
  ),
);

void main() {
  group('kod planu', () {
    test('odtwarza plan, datę i podpis trenera', () {
      final code = encodePlanCode(
        _plan(),
        sharedAt: _sharedAt,
        author: ' Jan Kubasiak ',
      );
      expect(code, startsWith('PLANER1.'));
      expect(code, endsWith('.'));

      final shared = decodePlanCode(code);
      expect(planToJson(shared.plan), planToJson(_plan()));
      expect(shared.source.originId, 'plan-1766233500000000');
      expect(shared.source.sharedAt, _sharedAt);
      expect(shared.source.author, 'Jan Kubasiak');
    });

    test('jest dużo krótszy niż sam plan', () {
      final code = encodePlanCode(_plan(), sharedAt: _sharedAt);
      expect(code.length, lessThan(600));
    });

    test('wiadomość mówi, co zrobić, i daje się wkleić w całości', () {
      final message = planShareMessage(
        _plan(),
        sharedAt: _sharedAt,
        author: 'Jan Kubasiak',
      );
      expect(
        message,
        startsWith('Plan treningowy „Siła i kondycja” od Jan Kubasiak.'),
      );
      expect(message, contains('„Wklej kod”'));
      expect(decodePlanCode(message).plan.name, 'Siła i kondycja');
    });

    test('bez podpisu wiadomość nie wspomina autora', () {
      final message = planShareMessage(_plan(), sharedAt: _sharedAt);
      expect(message, startsWith('Plan treningowy „Siła i kondycja”.'));
      expect(decodePlanCode(message).source.author, isEmpty);
    });

    test('kod złamany na wiersze przez komunikator nadal działa', () {
      final code = encodePlanCode(_plan(), sharedAt: _sharedAt);
      final wrapped = StringBuffer('Cześć, łap plan:\n');
      for (var start = 0; start < code.length; start += 40) {
        wrapped.write(
          '${code.substring(start, (start + 40).clamp(0, code.length))}\n ',
        );
      }
      wrapped.write('\nPozdrawiam!');
      expect(decodePlanCode(wrapped.toString()).plan.workouts, hasLength(1));
    });

    test('ucięty kod zgłasza niepełną wiadomość', () {
      final code = encodePlanCode(_plan(), sharedAt: _sharedAt);
      expect(
        () => decodePlanCode(code.substring(0, code.length - 30)),
        _fails('niepełny'),
      );
      expect(
        () => decodePlanCode('${code.substring(0, code.length - 31)}.'),
        _fails('niepełny'),
      );
    });

    test('zmieniony znak wykrywa suma kontrolna', () {
      final code = encodePlanCode(_plan(), sharedAt: _sharedAt);
      final middle = code.length ~/ 2;
      final changed =
          code.substring(0, middle) +
          (code[middle] == 'A' ? 'B' : 'A') +
          code.substring(middle + 1);
      expect(() => decodePlanCode(changed), _fails('uszkodzony'));
    });

    test('tekst bez kodu i kod z nowszej wersji mają własne komunikaty', () {
      expect(
        () => decodePlanCode('Hej, jutro trening?'),
        _fails('nie ma kodu'),
      );
      final newer = const PlanCode().version + 1;
      expect(
        () => decodePlanCode('PLANER$newer.abc.'),
        _fails('nowszej wersji'),
      );
    });

    test('ogromny numer wersji jest nowszą wersją, a nie awarią', () {
      final code = encodePlanCode(_plan(), sharedAt: _sharedAt);
      final body = code.substring(code.indexOf('.'));
      expect(
        () => decodePlanCode('PLANER${'9' * 30}$body'),
        _fails('nowszej wersji'),
      );
    });

    test('plan z tygodniami ma nowszy format i idzie bez początku', () {
      final started = _plan()
          .copyWith(blocks: [PlanBlock(weeks: 4, workouts: _plan().workouts)])
          .startingIn(TrainingWeek.of(_sharedAt), now: _sharedAt);
      final code = encodePlanCode(started, sharedAt: _sharedAt);
      expect(code, startsWith('PLANER2.'));
      expect(
        encodePlanCode(_plan(), sharedAt: _sharedAt),
        startsWith('PLANER1.'),
      );
      final read = decodePlanCode(code).plan;
      expect(read.weekCount, 4);
      expect(read.schedule, isNull);

      // Nowsza wersja planu nie cofa podopiecznego do początku.
      final own = PlanImport.of(
        decodePlanCode(code),
        ownPlans: const [],
        newId: 'u-klienta',
      ).plan.startingIn(TrainingWeek.of(_sharedAt), now: _sharedAt);
      final updated = PlanImport.of(
        decodePlanCode(
          encodePlanCode(
            started,
            sharedAt: _sharedAt.add(const Duration(days: 1)),
          ),
        ),
        ownPlans: [own],
        newId: 'inny',
      );
      expect(updated.kind, PlanImportKind.updated);
      expect(updated.plan.schedule, own.schedule);
    });

    test('plan od trenera udostępnia się bez starego źródła', () {
      final fromTrainer = _plan(
        source: PlanSource(
          originId: 'plan-1',
          sharedAt: DateTime(2026, 1, 1),
          author: 'Inny trener',
        ),
      );
      final shared = decodePlanCode(
        encodePlanCode(fromTrainer, sharedAt: _sharedAt, author: 'Jan'),
      );
      expect(shared.plan.source, isNull);
      expect(shared.source.author, 'Jan');
    });
  });

  group('dodanie planu z kodu', () {
    SharedPlan shared(DateTime sharedAt, {String name = 'Siła i kondycja'}) =>
        decodePlanCode(
          encodePlanCode(
            _plan(name: name),
            sharedAt: sharedAt,
            author: 'Jan',
          ),
        );

    TrainingPlan installed(DateTime sharedAt) => TrainingPlan(
      id: 'plan-lokalny',
      name: 'Stara nazwa',
      source: PlanSource(
        originId: 'plan-1766233500000000',
        sharedAt: sharedAt,
        author: 'Jan',
      ),
    );

    test('nowy plan dostaje nowy identyfikator i źródło', () {
      final import = PlanImport.of(
        shared(_sharedAt),
        ownPlans: [_plan()],
        newId: 'plan-nowy',
      );
      expect(import.kind, PlanImportKind.added);
      expect(import.plan.id, 'plan-nowy');
      expect(import.plan.source?.author, 'Jan');
      expect(import.plan.isFromTrainer, isTrue);
    });

    test(
      'nowsza wersja zastępuje poprzednią pod tym samym identyfikatorem',
      () {
        final import = PlanImport.of(
          shared(_sharedAt, name: 'Siła i kondycja, blok 2'),
          ownPlans: [installed(DateTime(2026, 12, 1))],
          newId: 'plan-nowy',
        );
        expect(import.kind, PlanImportKind.updated);
        expect(import.plan.id, 'plan-lokalny');
        expect(import.plan.name, 'Siła i kondycja, blok 2');
        expect(import.existing?.name, 'Stara nazwa');
      },
    );

    test('testy i wyłączony asystent dochodzą do klienta', () {
      final test = TestDay(
        date: DateTime(2027, 2, 14),
        taper: TaperMode.days14,
        exercises: [
          TestedExercise(name: 'Weighted Pull-up', kind: TestKind.oneRepMax),
        ],
      );
      final received = decodePlanCode(
        encodePlanCode(
          _plan(assistantEnabled: false, tests: [test]),
          sharedAt: _sharedAt,
          author: 'Jan',
        ),
      );
      for (final own in [
        <TrainingPlan>[],
        [installed(DateTime(2026, 12, 1))],
      ]) {
        final plan = PlanImport.of(received, ownPlans: own, newId: 'x').plan;
        expect(plan.assistantEnabled, isFalse, reason: 'własne: $own');
        expect(plan.tests.single.date, test.date);
        expect(plan.tests.single.taper, TaperMode.days14);
        expect(plan.tests.single.exercises.single.name, 'Weighted Pull-up');
      }
    });

    test('rozpoznaje tę samą i starszą wersję', () {
      expect(
        PlanImport.of(
          shared(_sharedAt),
          ownPlans: [installed(_sharedAt)],
          newId: 'x',
        ).kind,
        PlanImportKind.same,
      );
      expect(
        PlanImport.of(
          shared(DateTime(2026, 11, 1)),
          ownPlans: [installed(_sharedAt)],
          newId: 'x',
        ).kind,
        PlanImportKind.older,
      );
    });
  });

  test('własna kopia planu od trenera nie ma źródła', () {
    final fromTrainer = _plan(
      source: PlanSource(originId: 'plan-1', sharedAt: _sharedAt),
    );
    expect(fromTrainer.copyWith(name: 'Inna').source, isNotNull);
    expect(fromTrainer.ownCopy(id: 'plan-2', name: 'Moja').source, isNull);
  });

  test('źródło planu przechodzi przez zapis', () {
    final fromTrainer = _plan(
      source: PlanSource(
        originId: 'plan-1',
        sharedAt: _sharedAt,
        author: 'Jan Kubasiak',
      ),
    );
    final source = planFromJson(planToJson(fromTrainer)).source!;
    expect(source.originId, 'plan-1');
    expect(source.sharedAt, _sharedAt);
    expect(source.author, 'Jan Kubasiak');
    expect(planFromJson(planToJson(_plan())).source, isNull);
  });
}
