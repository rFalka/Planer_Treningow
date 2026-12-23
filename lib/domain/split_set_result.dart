import 'errors.dart';
import 'formatting.dart';
import 'language.dart';
import 'set_result.dart';

/// Część serii, np. jedna mini-seria klastra: powtórzenia albo sekundy
/// i ciężar.
typedef SetPart = ({int value, double? weightKg});

/// Wynik serii zapisanej w częściach: klastra, drop setu albo kilku
/// powtórzeń na czas.
///
/// [value] to suma części, a [weightKg] najcięższa z nich, więc historia
/// i wykresy traktują taką serię jak każdą inną.
class SplitSetResult extends SetResult {
  SplitSetResult({
    required super.measure,
    required List<SetPart> parts,
    super.reserve,
    super.side,
  }) : parts = List.unmodifiable(parts),
       super(
         value: parts.fold(0, (sum, part) => sum + part.value),
         weightKg: _heaviest(parts),
       ) {
    if (parts.every((part) => part.value == 0)) {
      throw ValidationException(
        tr(
          '${measure.label}: wpisz wynik co najmniej jednej części serii.',
          '${measure.label}: enter a result for at least one part of the set.',
        ),
      );
    }
    for (final part in parts) {
      // Sprawdza każdą liczbę tą samą regułą co zwykłą serię.
      SetResult(measure: measure, value: part.value, weightKg: part.weightKg);
    }
  }

  /// Seria z tym samym ciężarem w każdej części. Zera na końcu to części,
  /// których nie było, więc odpadają.
  factory SplitSetResult.even({
    required Measure measure,
    required List<int> values,
    double? weightKg,
    int? reserve,
    Side? side,
  }) {
    final done = values.lastIndexWhere((value) => value != 0) + 1;
    return SplitSetResult(
      measure: measure,
      reserve: reserve,
      side: side,
      parts: [
        for (final value in values.take(done > 0 ? done : 1))
          (value: value, weightKg: weightKg),
      ],
    );
  }

  /// Kolejne części serii, od pierwszej.
  final List<SetPart> parts;

  static double? _heaviest(List<SetPart> parts) => parts
      .map((part) => part.weightKg)
      .nonNulls
      .fold<double?>(
        null,
        (heaviest, kg) => heaviest == null || kg > heaviest ? kg : heaviest,
      );

  bool get _hasOneWeight => parts.every((part) => part.weightKg == weightKg);

  /// Np. „2 + 2 + 2 powt. × 100 kg · RIR 2” albo, gdy ciężar się zmieniał,
  /// „10 × 40 kg + 8 × 32,5 kg”.
  @override
  String get summary {
    final weight = weightKg;
    final text = !_hasOneWeight
        ? parts
              .map((part) => '${part.value} × ${_formatKg(part.weightKg)}')
              .join(' + ')
        : [
            formatParts(measure, [for (final part in parts) part.value]),
            if (weight != null) _formatKg(weight),
          ].join(' × ');
    return [
      text,
      if (reserve case final reserve?) '${measure.reserveLabel} $reserve',
    ].join(' · ');
  }

  static String _formatKg(double? kilograms) =>
      '${formatWeight(kilograms ?? 0)} kg';
}

/// Części serii w jednym wierszu, np. „2 + 2 + 2 powt.”, a gdy jest ich dużo
/// i są równe, „10 × 3 powt.”.
String formatParts(Measure measure, List<int> values) {
  final isEven = values.every((value) => value == values.first);
  final text = isEven && values.length > 4
      ? '${values.length} × ${values.first}'
      : values.join(' + ');
  return switch (measure) {
    Measure.reps => formatReps(text),
    Measure.seconds => '$text s',
    Measure.lengths => text,
  };
}
