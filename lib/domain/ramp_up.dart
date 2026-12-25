import 'errors.dart';
import 'formatting.dart';
import 'language.dart';

/// Sprawdza ciężar docelowy. W ćwiczeniu z masą ciała ([usesBodyweight]) to
/// obciążenie, więc 0 oznacza samą masę ciała.
void checkTargetWeight(double targetKg, {required bool usesBodyweight}) {
  // Zapis z zaprzeczeniem odrzuca też NaN.
  if (usesBodyweight) {
    if (targetKg >= 0 && targetKg <= 1000) return;
    throw ValidationException(
      tr(
        'Obciążenie docelowe: podaj od 0 do 1000 kg.',
        'Target added weight: enter 0 to 1000 kg.',
      ),
    );
  }
  if (targetKg > 0 && targetKg <= 1000) return;
  throw ValidationException(
    tr(
      'Ciężar docelowy: podaj więcej niż 0 i najwyżej 1000 kg.',
      'Target weight: enter more than 0 and at most 1000 kg.',
    ),
  );
}

/// Obciążenie serii rozgrzewkowej.
///
/// Plany podają je na cztery sposoby: sama sztanga, masa ciała, procent
/// ciężaru docelowego albo stały ciężar. Każdy z nich inaczej wylicza ciężar.
sealed class RampLoad {
  const RampLoad();

  /// Opis dla użytkownika, zanim poda ciężar docelowy.
  String get label;

  /// Zapis używany w planach.
  String get notation;

  /// Sugerowany ciężar w kg; `null` oznacza serię bez obciążenia.
  double? weightFor(double targetKg, {required double? barKg});
}

class BarLoad extends RampLoad {
  const BarLoad();

  @override
  String get label => tr('sama sztanga', 'empty bar');

  @override
  String get notation => 'bar';

  @override
  double? weightFor(double targetKg, {required double? barKg}) => barKg;
}

class BodyweightLoad extends RampLoad {
  const BodyweightLoad();

  @override
  String get label => tr('masa ciała', 'body weight');

  @override
  String get notation => 'BW';

  @override
  double? weightFor(double targetKg, {required double? barKg}) => null;
}

class PercentLoad extends RampLoad {
  PercentLoad(this.percent) {
    if (percent < 1 || percent > 100) {
      throw ValidationException(
        tr(
          'Seria rozgrzewkowa: $percent% jest poza zakresem 1–100%.',
          'Warm-up set: $percent% is outside the range 1–100%.',
        ),
      );
    }
  }

  /// Najmniejsza zmiana ciężaru: po jednym talerzu 1,25 kg na stronę.
  static const _stepKg = 2.5;

  final int percent;

  @override
  String get label =>
      tr('$percent% ciężaru docelowego', '$percent% of the target weight');

  @override
  String get notation => '@ $percent%';

  /// Zaokrągla do ciężaru, który da się założyć. Przy sztandze liczy kroki od
  /// jej masy, bo np. na sztandze 22 kg da się złożyć 27 kg, ale nie 27,5 kg.
  @override
  double weightFor(double targetKg, {required double? barKg}) {
    final base = barKg ?? 0;
    final steps = ((targetKg * percent / 100 - base) / _stepKg).round();
    return steps <= 0 ? base : base + steps * _stepKg;
  }
}

/// Stały ciężar, który nie zależy od docelowego, np. pierwsza seria zawsze
/// z 40 kg. W ćwiczeniu z masą ciała to samo obciążenie.
class KilogramLoad extends RampLoad {
  KilogramLoad(this.kilograms) {
    // Zapis z zaprzeczeniem odrzuca też NaN.
    if (!(kilograms > 0 && kilograms <= _max)) {
      throw ValidationException(
        tr(
          'Seria rozgrzewkowa: ciężar podaj większy niż 0 i najwyżej $_max kg.',
          'Warm-up set: enter a weight above 0 and at most $_max kg.',
        ),
      );
    }
  }

  static const _max = 1000;

  final double kilograms;

  @override
  String get label => '${formatWeight(kilograms)} kg';

  /// Kropka, a nie znak z bieżącego języka, bo to zapis do pliku.
  @override
  String get notation =>
      '@ ${formatWeight(kilograms).replaceFirst(',', '.')} kg';

  @override
  double weightFor(double targetKg, {required double? barKg}) => kilograms;
}

/// Jedna seria rozgrzewkowa: liczba powtórzeń i obciążenie.
class RampSet {
  RampSet(this.reps, this.load) {
    if (reps < 1) {
      throw ValidationException(
        tr(
          'Seria rozgrzewkowa musi mieć co najmniej 1 powtórzenie.',
          'A warm-up set must have at least 1 rep.',
        ),
      );
    }
  }

  final int reps;
  final RampLoad load;

  @override
  String toString() => '$reps ${load.notation}';
}

/// Serie rozgrzewkowe jednego ćwiczenia, które doprowadzają do ciężaru
/// docelowego, np. „10 bar, 6 @ 60%, 3 @ 80%”.
///
/// To co innego niż rozgrzewka na początku treningu (`WorkoutPhase.warmUp`),
/// stąd osobna nazwa.
class RampUp {
  RampUp(List<RampSet> sets, {this.barKg}) : sets = List.unmodifiable(sets) {
    if (sets.isEmpty) {
      throw ValidationException(
        tr(
          'Podaj co najmniej 1 serię rozgrzewkową.',
          'Enter at least 1 warm-up set.',
        ),
      );
    }
    final bar = barKg;
    if (bar != null && !(bar > 0 && bar <= _maxBarKg)) {
      throw ValidationException(
        tr(
          'Ciężar sztangi: podaj od 1 do 100 kg.',
          'Bar weight: enter 1 to 100 kg.',
        ),
      );
    }
    if (bar == null && usesBar) {
      throw ValidationException(
        tr(
          'Seria z samą sztangą wymaga podania ciężaru sztangi.',
          'A set with the empty bar needs the bar weight.',
        ),
      );
    }
  }

  /// Czyta zapis z planu. Rozumie skrót („10 bar, 8 @ 40 kg, 6 @ 60%”) i pełną
  /// postać skopiowaną z PDF („OHP: 10 reps bar, 6 reps @ ~60% target set
  /// weight”).
  factory RampUp.parse(String text, {double? barKg}) {
    final sets = text
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceFirst(_exerciseName, '')
        .split(_separator)
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .map(_parseSet)
        .toList();
    return RampUp(sets, barKg: barKg);
  }

  static const _maxBarKg = 100;

  /// Nazwa ćwiczenia przed dwukropkiem, którą plany w PDF podają na początku.
  static final _exerciseName = RegExp('^[^:]*:');

  /// Przecinek między seriami, ale nie ten w liczbie, np. „42,5 kg”.
  static final _separator = RegExp(r'(?<!\d),|,(?!\d)');

  static final _setPattern = RegExp(
    r'^(\d{1,2})(?!\d)\s*(?:x|reps?|powt\.?)?\s*(?:per side|na stronę)?\s*'
    r'(?:(?:with the |sama )?(bar|sztanga)|(bw|masa ciała)|'
    r'@?\s*~?\s*(\d{1,3})\s*%.*|@?\s*~?\s*(\d{1,4}(?:[.,]\d{1,2})?)\s*kg)$',
    caseSensitive: false,
  );

  static RampSet _parseSet(String text) {
    final match = _setPattern.firstMatch(text);
    if (match == null) {
      throw ValidationException(
        tr(
          'Nie rozumiem serii „$text”. Przykład: 10 bar, 4 BW, 8 @ 40 kg, '
              '6 @ 60%.',
          'Cannot read the set “$text”. Example: 10 bar, 4 BW, 8 @ 40 kg, 6 @ '
              '60%.',
        ),
      );
    }
    return RampSet(int.parse(match[1]!), switch ((match[4], match[5])) {
      (final percent?, _) => PercentLoad(int.parse(percent)),
      (_, final kilograms?) => KilogramLoad(
        double.parse(kilograms.replaceFirst(',', '.')),
      ),
      _ when match[2] != null => const BarLoad(),
      _ => const BodyweightLoad(),
    });
  }

  final List<RampSet> sets;

  /// Masa sztangi; `null`, gdy ćwiczenie wykonuje się bez niej.
  final double? barKg;

  bool get usesBar => sets.any((set) => set.load is BarLoad);

  /// Zgłasza błąd, gdy z ciężaru docelowego nie da się wyliczyć serii.
  void checkTarget(double targetKg, {bool usesBodyweight = false}) =>
      usesBodyweight
      ? checkTargetWeight(targetKg, usesBodyweight: true)
      : weightsFor(targetKg);

  /// Sugerowane ciężary kolejnych serii; `null` to seria bez obciążenia.
  List<double?> weightsFor(double targetKg) {
    checkTargetWeight(targetKg, usesBodyweight: false);
    if (targetKg < (barKg ?? 0)) {
      throw ValidationException(
        tr(
          'Ciężar docelowy jest mniejszy niż sama sztanga.',
          'The target weight is lower than the empty bar.',
        ),
      );
    }
    return [for (final set in sets) set.load.weightFor(targetKg, barKg: barKg)];
  }

  /// Obciążenia serii w ćwiczeniu z masą ciała, np. w podciąganiu.
  ///
  /// Procent liczy się od masy ciała razem z obciążeniem docelowym
  /// [addedKg], a wynik jest znów obciążeniem, zaokrąglonym do [stepKg].
  /// `null` to sama masa ciała: seria „BW” albo procent, który wypada
  /// poniżej masy ciała.
  List<double?> addedWeightsFor(
    double addedKg, {
    required double bodyWeightKg,
    double stepKg = PercentLoad._stepKg,
  }) {
    checkTarget(addedKg, usesBodyweight: true);
    final total = bodyWeightKg + addedKg;
    return [
      for (final set in sets)
        switch (set.load) {
          PercentLoad(:final percent) => _added(
            total * percent / 100 - bodyWeightKg,
            stepKg,
          ),
          KilogramLoad(:final kilograms) => kilograms,
          BarLoad() || BodyweightLoad() => null,
        },
    ];
  }

  static double? _added(double kilograms, double stepKg) {
    final steps = (kilograms / stepKg).round();
    return steps <= 0 ? null : steps * stepKg;
  }

  /// Skrócony zapis, który [RampUp.parse] odczyta z powrotem.
  @override
  String toString() => sets.join(', ');
}
