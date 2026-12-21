import 'errors.dart';
import 'formatting.dart';

/// To, co się liczy w serii: powtórzenia, czas albo długości toru.
enum Measure {
  reps(label: 'Powtórzenia', reserveLabel: 'RIR'),
  seconds(label: 'Czas (s)', reserveLabel: 'SIR'),
  lengths(label: 'Długości toru', reserveLabel: 'Zapas (dł.)');

  const Measure({required this.label, required this.reserveLabel});

  /// Nazwa pola w formularzu wyniku.
  final String label;

  /// Nazwa zapasu: RIR (powtórzenia) lub SIR (sekundy).
  final String reserveLabel;

  String format(int value) => switch (this) {
    Measure.reps => '$value powt.',
    Measure.seconds => formatDuration(Duration(seconds: value)),
    Measure.lengths => value == 1 ? '1 długość' : '$value długości',
  };
}

/// Strona ciała w ćwiczeniu wykonywanym osobno na każdą stronę.
enum Side {
  left(label: 'lewa', accusative: 'lewą', genitive: 'lewej'),
  right(label: 'prawa', accusative: 'prawą', genitive: 'prawej');

  const Side({
    required this.label,
    required this.accusative,
    required this.genitive,
  });

  /// Formy do zdań: „lewa strona”, „zapisz lewą stronę”, „od lewej strony”.
  final String label;
  final String accusative;
  final String genitive;

  Side get other => this == left ? right : left;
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
      throw const ValidationException(
        'Serię do upadku (AMRAP) zapisuje się tylko w powtórzeniach.',
      );
    }
    if (value < 0 || value > _maxValue) {
      throw ValidationException(
        '${measure.label}: podaj liczbę od 0 do $_maxValue.',
      );
    }
    final weight = weightKg;
    if (weight != null && !(weight >= 0 && weight <= _maxWeightKg)) {
      // Zapis z zaprzeczeniem odrzuca też NaN, dla którego każde porównanie
      // daje fałsz.
      throw const ValidationException('Ciężar: podaj od 0 do 1000 kg.');
    }
    final left = reserve;
    if (left != null && (left < 0 || left > _maxReserve)) {
      throw ValidationException(
        '${measure.reserveLabel}: podaj liczbę od 0 do $_maxReserve.',
      );
    }
  }

  static const _maxValue = 9999;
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
        'do upadku'
      else if (reserve != null)
        '${measure.reserveLabel} $reserve',
    ].join(' · ');
  }
}
