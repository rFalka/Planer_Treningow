import 'dart:math' as math;

import '../endurance_protocol.dart';
import '../errors.dart';
import '../formatting.dart';
import '../int_range.dart';
import '../language.dart';
import '../reduced_load.dart';
import '../set_result.dart';
import '../split_set_result.dart';

part 'cluster.dart';
part 'drop_set.dart';
part 'emom.dart';
part 'rest_pause.dart';
part 'timed_amrap.dart';
part 'timed_reps.dart';

/// Technika specjalistyczna: co dzieje się w jednej serii, gdy nie jest ona
/// zwykłym ciągiem powtórzeń.
///
/// Serie, długie przerwy i ciężar zna ćwiczenie, a technika mówi, z czego
/// składa się seria, kto odmierza czas i kiedy wyszła w całości. Klasa jest
/// `sealed`, więc o nowej technice kompilator przypomni w zapisie do pliku,
/// w kreatorze i na ekranie treningu.
sealed class Technique {
  const Technique();

  /// Nazwa na liście i w nagłówku, np. „Klaster”.
  String get name;

  /// Zasady dla osoby, która techniki nie zna.
  String get rules;

  Measure get measure => Measure.reps;

  /// Cel jednej serii, np. „(2 + 2 + 2) powt.”.
  String get goal;

  /// Co poza celem trzeba wiedzieć w trakcie, np. „30 s między mini-seriami”.
  String? get detail => null;

  /// Wyniki kolejnych części serii zrobionej według planu; pusta lista, gdy
  /// seria ma jeden wynik.
  List<int> get plannedParts;

  /// Nazwa części [index] (od zera), np. „Mini-seria 1”.
  String partName(int index);

  /// Czas, który odlicza się od startu do końca serii; `null`, gdy serii nie
  /// kończy zegar.
  Duration? get countdown => null;

  /// Czy przy serii ma sens RIR.
  bool get hasReserve => true;

  /// Czy technika jest całym zadaniem. Pojedynczej serii się wtedy nie liczy:
  /// „10 × 3 powt. co 1 min”, a nie „1 × 10 × 3 powt.”.
  bool get isWholeTask => false;

  /// Czy ćwiczenie można robić na zmianę z innym.
  bool get canBeGrouped => true;

  /// Czy seria wyszła w całości i na górnej granicy planu. Dopiero wtedy
  /// można podbić ciężar.
  bool isFull(SetResult result);

  /// Około połowy pracy w serii. Lżejszy tydzień używa tego, gdy nie ma
  /// z czego ująć całych serii.
  Technique get halved;

  /// Czy [result] ma co najmniej tyle części i powtórzeń, ile [goals].
  static bool _reaches(SetResult result, List<int> goals) =>
      result is SplitSetResult &&
      result.parts.length >= goals.length &&
      goals.indexed.every((goal) => result.parts[goal.$1].value >= goal.$2);

  static void _check(bool isRight, String message) {
    if (!isRight) throw ValidationException(message);
  }

  static void _checkPause(Duration pause, {Duration min = Duration.zero}) =>
      _check(
        pause >= min && pause <= const Duration(minutes: 5),
        tr(
          'Krótka przerwa może trwać od ${min.inSeconds} s do 5 min.',
          'The short rest can last from ${min.inSeconds} s to 5 min.',
        ),
      );
}

/// Technika, w której ćwiczący sam kończy każdą część, a zegar odmierza
/// krótką przerwę przed następną.
sealed class PausedTechnique extends Technique {
  const PausedTechnique();

  /// Przerwa między częściami serii.
  Duration get pause;

  /// Cel części [index] (od zera), np. „2 powt.”.
  String partGoal(int index);
}

/// Technika, w której zegar prowadzi przez całą serię.
sealed class ClockedTechnique extends Technique {
  const ClockedTechnique();

  /// Odcinki do odliczenia, po czasie na przygotowanie.
  EnduranceProtocol protocolAfter(Duration preparation);

  /// Co robi się w każdej części, np. „3 powt.”.
  String get partGoal;

  static List<ProtocolPart> _warmUp(Duration preparation) => [
    if (preparation > Duration.zero)
      IntervalPart(lengths: [SegmentLength.time(preparation)]),
  ];
}
