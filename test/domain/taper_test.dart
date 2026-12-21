import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/exercise.dart';
import 'package:planer_treningow/domain/int_range.dart';
import 'package:planer_treningow/domain/strength_test.dart';
import 'package:planer_treningow/domain/taper.dart';
import 'package:planer_treningow/domain/workout.dart';
import 'package:planer_treningow/domain/workout_variant.dart';

StrengthExercise _strength(
  String name, {
  int sets = 5,
  List<int> reserve = const [2, 2, 2, 1, 1],
  Set<int> amrap = const {},
  bool isolation = false,
}) => StrengthExercise(
  name: name,
  reps: IntRange(3, 3),
  sets: sets,
  reserveTargets: reserve,
  amrapSets: amrap,
  isIsolation: isolation,
  tracksWeight: true,
);

final _workout = Workout(
  name: 'Pull',
  mainExercises: [
    _strength('Pull-up'),
    _strength('Row', sets: 3, reserve: const [2, 2, 0], amrap: const {2}),
    _strength('Curl', sets: 3, reserve: const [1], isolation: true),
  ],
);

void main() {
  test('taper: połowa serii, te same powtórzenia i RIR, bez izolacji', () {
    final tapered = Taper.apply(_workout, TaperPhase.taper);

    expect(tapered.name, 'Pull · taper');
    final main = tapered.exercisesIn(WorkoutPhase.main);
    expect(main.map((exercise) => exercise.name), ['Pull-up', 'Row']);
    final pullUp = main.first as StrengthExercise;
    expect(pullUp.sets, 3);
    expect(pullUp.reserveTargets, [2, 1, 1]);
    expect(pullUp.reps, IntRange(3, 3));
  });

  test('taper zamienia serię do upadku na RIR 1', () {
    final row = Taper.taper(
      _strength('Row', sets: 3, reserve: const [2, 2, 0], amrap: const {2}),
    );

    expect(row.sets, 2);
    expect(row.reserveTargets, [2, 1]);
    expect(row.hasAmrap, isFalse);
  });

  test('ostatnie dni: najwyżej 2 serie z RIR o 2 wyższym', () {
    final light = Taper.apply(_workout, TaperPhase.finalDays);

    expect(light.name, 'Pull · lekko przed testem');
    final pullUp = light.exercisesIn(WorkoutPhase.main).first;
    expect(pullUp.sets, 2);
    expect(pullUp.reserveTargets, [4, 3]);
  });

  test('w dniu testu zwykły trening zostaje bez zmian', () {
    expect(Taper.apply(_workout, TaperPhase.testDay), same(_workout));
    expect(Taper.variantFor(TaperPhase.testDay), isNull);
    expect(Taper.variantFor(TaperPhase.taper), WorkoutVariant.taper);
  });

  test('taper i ostatnie dni to treningi z mniejszą pracą, test nie', () {
    expect(WorkoutVariant.taper.isReduced, isTrue);
    expect(WorkoutVariant.finalDays.isReduced, isTrue);
    expect(WorkoutVariant.test.isReduced, isFalse);
  });
}
