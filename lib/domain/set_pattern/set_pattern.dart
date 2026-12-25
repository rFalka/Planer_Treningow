import 'dart:math' as math;

import '../errors.dart';
import '../formatting.dart';
import '../int_range.dart';
import '../language.dart';
import '../reduced_load.dart';

part 'back_off.dart';
part 'pyramid.dart';

/// Miejsce serii w układzie: w drodze do najcięższej, najcięższa (top set)
/// albo po niej.
enum SetPlace { before, top, after }

/// Seria układu: powtórzenia, ciężar w stosunku do top setu i RIR.
class PatternSet {
  PatternSet({
    required this.reps,
    this.share = 1,
    int? reserve,
    this.isAmrap = false,
  }) : reserve = isAmrap ? 0 : reserve {
    // Zapis z zaprzeczeniem odrzuca też NaN.
    if (!(share >= minShare && share <= 1)) {
      throw ValidationException(
        tr(
          'Ciężar serii to od ${formatPercent(minShare)} do 100% top setu.',
          'The weight of a set is ${formatPercent(minShare)} to 100% of the '
              'top set.',
        ),
      );
    }
    if (reserve != null && reserve < 0) {
      throw ValidationException(
        tr('RIR nie może być ujemny.', 'RIR cannot be negative.'),
      );
    }
  }

  static const minShare = 0.1;

  final IntRange reps;

  /// Jaką częścią ciężaru top setu jest ciężar tej serii, np. 0,85.
  final double share;

  /// RIR z planu; `null`, gdy plan go nie podaje. W serii do upadku 0.
  final int? reserve;

  /// Seria do upadku (AMRAP).
  final bool isAmrap;

  /// Ciężar serii, gdy najcięższa ma [topKg]. W ćwiczeniu z masą ciała
  /// [bodyKg] procent liczy się od całości, a wynikiem jest obciążenie.
  double loadFrom(double topKg, {required double stepKg, double bodyKg = 0}) =>
      share == 1
      ? topKg
      : reducedLoad(topKg, 1 - share, stepKg: stepKg, bodyKg: bodyKg);

  /// Ciężar top setu, z którego wynikałby ciężar [kilograms] tej serii.
  double topFrom(
    double kilograms, {
    required double stepKg,
    double bodyKg = 0,
  }) => roundWeight(
    (((kilograms + bodyKg) / share - bodyKg) / stepKg).round() * stepKg,
  );

  /// RIR jak w planie, np. „2” albo „A”; `null`, gdy go nie ma.
  String? get reserveText => isAmrap ? 'A' : reserve?.toString();

  /// Ta sama seria z RIR [reserve] i bez pracy do upadku.
  PatternSet withReserve(int? reserve) =>
      PatternSet(reps: reps, share: share, reserve: reserve);

  @override
  bool operator ==(Object other) =>
      other is PatternSet &&
      other.reps == reps &&
      other.share == share &&
      other.reserve == reserve &&
      other.isAmrap == isAmrap;

  @override
  int get hashCode => Object.hash(reps, share, reserve, isAmrap);
}

/// Seria układu razem z jej miejscem.
typedef PlacedSet = ({SetPlace place, PatternSet set});

/// Układ serii ćwiczenia siłowego, w którym jedna jest najcięższa, a ciężar
/// pozostałych liczy się z niej procentem.
///
/// Ćwiczenie pyta układ tylko o kolejne serie ([layout]), więc ekran treningu,
/// historia i progresja nie muszą wiedzieć, który to układ. Klasa jest
/// `sealed`, więc o nowym układzie kompilator przypomni w zapisie do pliku
/// i w kreatorze.
sealed class SetPattern {
  const SetPattern();

  /// Nazwa na liście i w nagłówku, np. „Piramida”.
  String get name;

  /// Zasady dla osoby, która układu nie zna.
  String get rules;

  /// Liczba serii, gdy wyznacza ją sam układ; `null`, gdy podaje ją
  /// ćwiczenie.
  int? get setCount => null;

  /// Kolejne serie ćwiczenia, które ma ich [sets], a w najcięższej [topReps]
  /// powtórzeń.
  List<PlacedSet> layout(int sets, IntRange topReps);

  /// Zapis w częściach do osobnych wierszy, np. serie ciężkie i lżejsze.
  List<String> describe(int sets, IntRange topReps);

  /// Krótki opis do nagłówka, gdy wszystkie serie widać niżej, np. „6 serii,
  /// top set 3–5 powt.”; `null`, gdy wystarcza cały zapis.
  String? summarize(IntRange topReps) => null;

  /// RIR wszystkich serii, gdy podaje go układ, a nie ćwiczenie; pusty, gdy
  /// go nie ma.
  String get reserveText => '';

  /// Czym seria różni się od pozostałych, np. „back-off”.
  String labelOf(SetPlace place);

  /// Ten sam układ, gdy ćwiczenie ma [sets] serii, np. w lżejszym tygodniu.
  SetPattern withSets(int sets) => this;

  /// Ten sam układ z RIR zmienionym przez [change] i bez serii do upadku;
  /// [change] dostaje RIR serii i to, czy była do upadku.
  SetPattern withReserve(int Function(int reserve, bool wasAmrap) change) =>
      this;

  /// Czy wyniki kolejnych serii da się uczciwie porównać z układem [other].
  /// Procenty nie mają znaczenia, bo ciężar i tak wynika z top setu.
  bool isComparableWith(SetPattern other);
}
