import 'errors.dart';
import 'formatting.dart';
import 'language.dart';
import 'ramp_up.dart';

/// Rodzaj obciążenia, który wybiera się w komórce z ciężarem.
enum RampUnit {
  percent('%'),
  kilograms('kg'),
  bar('bar'),
  bodyweight('BW');

  const RampUnit(this.label);

  final String label;

  /// Czy obok stoi liczba.
  bool get hasNumber => this == percent || this == kilograms;

  /// Pełna nazwa do menu.
  String get fullName => switch (this) {
    percent => tr('% ciężaru docelowego', '% of the target weight'),
    kilograms => tr('stały ciężar w kg', 'fixed weight in kg'),
    bar => tr('sama sztanga (bar)', 'empty bar (bar)'),
    bodyweight => tr('masa ciała (BW)', 'body weight (BW)'),
  };
}

/// Seria rozgrzewkowa w trakcie wpisywania: powtórzenia i ciężar w dwóch
/// komórkach. Niezmienna, tak jak szkice protokołu.
class RampSetDraft {
  RampSetDraft({this.reps = '', this.weight = '', this.unit = RampUnit.percent})
    : id = Object();

  RampSetDraft._(this.id, this.reps, this.weight, this.unit);

  factory RampSetDraft.of(RampSet set) {
    final (unit, weight) = switch (set.load) {
      BarLoad() => (RampUnit.bar, ''),
      BodyweightLoad() => (RampUnit.bodyweight, ''),
      PercentLoad(:final percent) => (RampUnit.percent, '$percent'),
      KilogramLoad(:final kilograms) => (
        RampUnit.kilograms,
        formatWeight(kilograms),
      ),
    };
    return RampSetDraft(reps: '${set.reps}', weight: weight, unit: unit);
  }

  /// Ten sam po każdej zmianie, żeby lista na ekranie wiedziała, który to
  /// wiersz.
  final Object id;
  final String reps;

  /// Liczba przed jednostką; bez znaczenia przy sztandze i masie ciała.
  final String weight;
  final RampUnit unit;

  RampSetDraft copyWith({String? reps, String? weight, RampUnit? unit}) =>
      RampSetDraft._(
        id,
        reps ?? this.reps,
        weight ?? this.weight,
        unit ?? this.unit,
      );

  /// Zapis planu mieści najwyżej dwie cyfry powtórzeń.
  static int readReps(String text) {
    final reps = int.tryParse(text.trim());
    return reps != null && reps >= 1 && reps <= 99
        ? reps
        : throw CellException(tr('Od 1 do 99.', '1 to 99.'));
  }

  RampLoad readLoad(String text) => switch (unit) {
    RampUnit.bar => const BarLoad(),
    RampUnit.bodyweight => const BodyweightLoad(),
    RampUnit.percent => PercentLoad(_readPercent(text)),
    RampUnit.kilograms => KilogramLoad(_readKilograms(text)),
  };

  static int _readPercent(String text) {
    final percent = int.tryParse(text.trim());
    return percent != null && percent >= 1 && percent <= 100
        ? percent
        : throw CellException(tr('Od 1 do 100%.', '1 to 100%.'));
  }

  /// Zaokrągla do 10 g, bo tyle mieści zapis planu.
  static double _readKilograms(String text) {
    final kilograms = double.tryParse(text.trim().replaceFirst(',', '.'));
    if (kilograms == null || !(kilograms >= 0.5 && kilograms <= 1000)) {
      throw CellException(tr('Od 0,5 do 1000 kg.', '0.5 to 1000 kg.'));
    }
    return (kilograms * 100).round() / 100;
  }

  RampSet read() => RampSet(readReps(reps), readLoad(weight));

  /// Serie z komórek; `null`, gdy ćwiczenie ich nie ma.
  static RampUp? readAll(List<RampSetDraft> sets, {required double? barKg}) =>
      sets.isEmpty
      ? null
      : RampUp([for (final set in sets) set.read()], barKg: barKg);

  @override
  String toString() => '$reps $weight ${unit.label}';
}
