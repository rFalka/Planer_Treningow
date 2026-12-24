import 'endurance_equipment.dart';
import 'errors.dart';
import 'language.dart';

/// Intensywność odcinka, tak jak zapisuje ją trener. Sprzęt i ćwiczący mogą
/// się zmienić, więc plan mówi zwykle o strefie, a nie o prędkości.
sealed class Intensity {
  const Intensity();

  /// Strefa, której mniej więcej odpowiada, od 1 do 5; `null`, gdy z samego
  /// zapisu nie wiadomo, np. przy podanej prędkości.
  int? get level;

  /// Poziom wartości [value], gdy kolejne poziomy kończą się na [limits].
  static int _levelIn(List<int> limits, int value) =>
      limits.where((limit) => value > limit).length + 1;

  /// Zapis w języku [language], np. „Z2” albo „tempo docelowe”.
  String notation(Language language);

  /// Zapis w bieżącym języku.
  String get label => notation(currentLanguage);

  @override
  String toString() => notation(Language.english);

  @override
  bool operator ==(Object other) =>
      other is Intensity && other.toString() == toString();

  @override
  int get hashCode => toString().hashCode;
}

/// Strefa tętna, od Z1 do Z5.
final class ZoneIntensity extends Intensity {
  ZoneIntensity(this.zone) {
    if (zone < 1 || zone > 5) {
      throw ValidationException(
        tr('Strefy są od Z1 do Z5.', 'Zones go from Z1 to Z5.'),
      );
    }
  }

  final int zone;

  @override
  int get level => zone;

  @override
  String notation(Language language) => 'Z$zone';
}

/// „Tempo docelowe”: ćwiczący sam szuka intensywności, przy której wykona
/// cały protokół.
final class TargetIntensity extends Intensity {
  const TargetIntensity();

  /// Mocno, ale tak, żeby wystarczyło na cały protokół.
  @override
  int get level => 4;

  @override
  String notation(Language language) => switch (language) {
    Language.polish => 'tempo docelowe',
    Language.english => 'target pace',
  };
}

/// Procent tętna maksymalnego.
final class HeartRateIntensity extends Intensity {
  HeartRateIntensity(this.percent) {
    if (percent < 40 || percent > 100) {
      throw ValidationException(
        tr(
          'Tętno: podaj od 40 do 100% maksymalnego.',
          'Heart rate: enter 40 to 100% of the maximum.',
        ),
      );
    }
  }

  final int percent;

  /// Te same granice, które mają strefy liczone od tętna maksymalnego.
  @override
  int get level => Intensity._levelIn(const [60, 70, 80, 90], percent);

  @override
  String notation(Language language) => '$percent% HRmax';
}

/// „Na maksa”: sprint, w którym daje się z siebie wszystko od początku.
/// Tętno nie zdąży wtedy dojść do żadnej strefy.
final class AllOutIntensity extends Intensity {
  const AllOutIntensity();

  @override
  int get level => 5;

  @override
  String notation(Language language) => switch (language) {
    Language.polish => 'na maksa',
    Language.english => 'all out',
  };
}

/// Odczuwany wysiłek w skali od 1 do 10, gdy nie ma czym go zmierzyć.
final class PerceivedIntensity extends Intensity {
  PerceivedIntensity(this.effort) {
    if (effort < min || effort > max) {
      throw ValidationException(
        tr('RPE: podaj od $min do $max.', 'RPE: enter $min to $max.'),
      );
    }
  }

  static const min = 1;
  static const max = 10;

  final int effort;

  /// Do 4 to wysiłek poniżej pierwszego progu, a od 7 powyżej drugiego.
  /// Skąd ten podział, opisuje `docs/struktury-wytrzymalosci.md`.
  @override
  int get level => Intensity._levelIn(const [2, 4, 6, 8], effort);

  @override
  String notation(Language language) => 'RPE $effort';
}

/// Procent mocy progowej (FTP), czyli mocy, którą utrzymuje się około
/// godziny.
final class ThresholdIntensity extends Intensity {
  ThresholdIntensity(this.percent) {
    if (percent < min || percent > max) {
      throw ValidationException(
        tr('FTP: podaj od $min do $max%.', 'FTP: enter $min to $max%.'),
      );
    }
  }

  static const min = 30;
  static const max = 250;

  final int percent;

  /// Granice stref mocy: 55, 75, 90 i 105% FTP.
  @override
  int get level => Intensity._levelIn(const [55, 75, 90, 105], percent);

  /// Ile to watów przy mocy progowej [power].
  int wattsFor(int power) => (power * percent / 100).round();

  @override
  String notation(Language language) => '$percent% FTP';
}

/// Dokładna wartość ze sprzętu: prędkość, poziom, moc albo czas na 500 m.
final class ExactIntensity extends Intensity {
  ExactIntensity(this.metric, double value) : value = metric.check(value);

  final EnduranceMetric metric;
  final double value;

  @override
  int? get level => null;

  @override
  String notation(Language language) => switch ((metric, language)) {
    (EnduranceMetric.level, Language.polish) => 'poziom ${value.round()}',
    (EnduranceMetric.level, Language.english) => 'level ${value.round()}',
    (EnduranceMetric.power, _) => '${value.round()} W',
    (EnduranceMetric.speed, Language.polish) =>
      '${_text.replaceFirst('.', ',')} km/h',
    (EnduranceMetric.speed, Language.english) => '$_text km/h',
    (EnduranceMetric.split, _) => '$_split/500 m',
  };

  String get _text => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toString();

  // Kropka, a nie znak z bieżącego języka, bo to także zapis do pliku.
  String get _split => formatSplit(value).replaceFirst(',', '.');
}
