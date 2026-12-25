import 'errors.dart';
import 'formatting.dart';
import 'int_range.dart';
import 'language.dart';

/// To, co się liczy w serii: powtórzenia, czas albo długości toru.
enum Measure {
  reps,
  seconds,
  lengths;

  /// Nazwa pola w formularzu wyniku.
  String get label => switch (this) {
    reps => tr('Powtórzenia', 'Reps'),
    seconds => tr('Czas (s)', 'Time (s)'),
    lengths => tr('Długości toru', 'Lane lengths'),
  };

  /// Nazwa zapasu: RIR (powtórzenia) lub SIR (sekundy).
  String get reserveLabel => switch (this) {
    reps => 'RIR',
    seconds => 'SIR',
    lengths => tr('Zapas (dł.)', 'Reserve (len.)'),
  };

  String format(int value) => switch (this) {
    Measure.reps => formatReps(value),
    Measure.seconds => formatDuration(Duration(seconds: value)),
    Measure.lengths =>
      value == 1
          ? tr('1 długość', '1 length')
          : tr('$value długości', '$value lengths'),
  };

  /// Zakres celu, np. „8-10 powt.”.
  String formatRange(IntRange range) => switch (this) {
    reps => formatReps(range),
    lengths when range.min != range.max => tr(
      '$range długości',
      '$range lengths',
    ),
    _ => format(range.max),
  };
}

/// Strona ciała w ćwiczeniu wykonywanym osobno na każdą stronę.
enum Side {
  left,
  right;

  /// Formy do zdań: „lewa strona”, „zapisz lewą stronę”, „od lewej strony”.
  String get label => _form('lewa', 'prawa');
  String get accusative => _form('lewą', 'prawą');
  String get genitive => _form('lewej', 'prawej');

  /// Skrót do zapisu serii, np. „P: 3, L: 2”.
  String get letter => switch (this) {
    Side.left => 'L',
    Side.right => tr('P', 'R'),
  };

  /// Po angielsku wszystkie formy są takie same.
  String _form(String left, String right) => switch (this) {
    Side.left => tr(left, 'left'),
    Side.right => tr(right, 'right'),
  };

  Side get other => this == left ? right : left;
}

/// Numery serii w wynikach ćwiczenia.
extension SetNumbers on List<SetResult> {
  /// Seria (od zera), do której należy wynik [index]: tyle wyników tej samej
  /// strony było przed nim.
  int setOf(int index) =>
      take(index).where((result) => result.side == this[index].side).length;
}

/// Wynik jednej wykonanej serii. Niezmienny: poprawka to nowy obiekt.
///
/// W ćwiczeniu jednostronnym każda strona ma osobny wynik ze stroną w [side].
class SetResult {
  SetResult({
    required this.measure,
    required this.value,
    this.weightKg,
    int? reserve,
    this.side,
    this.toFailure = false,
  }) : reserve = toFailure ? 0 : reserve {
    if (toFailure && measure != Measure.reps) {
      throw ValidationException(
        tr(
          'Serię do upadku (AMRAP) zapisuje się tylko w powtórzeniach.',
          'Only rep-based sets can be recorded as sets to failure '
              '(AMRAP).',
        ),
      );
    }
    if (value < 0 || value > maxValue) {
      throw ValidationException(
        tr(
          '${measure.label}: podaj liczbę od 0 do $maxValue.',
          '${measure.label}: enter a number from 0 to $maxValue.',
        ),
      );
    }
    final weight = weightKg;
    if (weight != null && !(weight >= 0 && weight <= _maxWeightKg)) {
      // Zapis z zaprzeczeniem odrzuca też NaN, dla którego każde porównanie
      // daje fałsz.
      throw ValidationException(
        tr('Ciężar: podaj od 0 do 1000 kg.', 'Weight: enter 0 to 1000 kg.'),
      );
    }
    final left = reserve;
    if (left != null && (left < 0 || left > _maxReserve)) {
      throw ValidationException(
        tr(
          '${measure.reserveLabel}: podaj liczbę od 0 do $_maxReserve.',
          '${measure.reserveLabel}: enter a number from 0 to '
              '$_maxReserve.',
        ),
      );
    }
  }

  /// Największa sensowna wartość; większa to pomyłka przy wpisywaniu.
  int get maxValue => 9999;

  static const _maxWeightKg = 1000;
  static const _maxReserve = 99;

  final Measure measure;

  /// Liczba powtórzeń, sekund lub długości, zależnie od [measure].
  final int value;

  /// Ciężar; `null`, gdy seria była bez obciążenia.
  final double? weightKg;

  /// RIR lub SIR; `null`, gdy użytkownik go nie podał. W serii do upadku
  /// zawsze 0.
  final int? reserve;

  /// Seria do upadku (AMRAP): RIR 0 bez szacowania, więc najpewniejsza dla
  /// modelu 1RM.
  final bool toFailure;

  /// Strona ciała; `null` w ćwiczeniu na obie strony naraz.
  final Side? side;

  /// Wynik w jednej linii, np. „8 powt. × 62,5 kg · RIR 2”.
  String get summary {
    final weight = weightKg;
    return [
      weight == null
          ? measure.format(value)
          : '${measure.format(value)} × ${formatWeight(weight)} kg',
      if (toFailure)
        tr('do upadku', 'to failure')
      else if (reserve != null)
        '${measure.reserveLabel} $reserve',
    ].join(' · ');
  }
}
