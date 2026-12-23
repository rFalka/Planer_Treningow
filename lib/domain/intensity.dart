import 'endurance_equipment.dart';
import 'errors.dart';
import 'language.dart';

/// Intensywność odcinka, tak jak zapisuje ją trener. Sprzęt i ćwiczący mogą
/// się zmienić, więc plan mówi zwykle o strefie, a nie o prędkości.
sealed class Intensity {
  const Intensity();

  /// Czy to wysiłek w strefach Z1–Z2; `null`, gdy z samego zapisu nie
  /// wiadomo, np. przy podanej prędkości.
  bool? get isEasy;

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
  bool get isEasy => zone <= 2;

  @override
  String notation(Language language) => 'Z$zone';
}

/// „Tempo docelowe”: ćwiczący sam szuka intensywności, przy której wykona
/// cały protokół.
final class TargetIntensity extends Intensity {
  const TargetIntensity();

  @override
  bool get isEasy => false;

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

  /// 70% to górna granica Z2 przy strefach liczonych od tętna maksymalnego.
  @override
  bool get isEasy => percent <= 70;

  @override
  String notation(Language language) => '$percent% HRmax';
}

/// Dokładna wartość ze sprzętu: prędkość, poziom, moc albo czas na 500 m.
final class ExactIntensity extends Intensity {
  ExactIntensity(this.metric, double value) : value = metric.check(value);

  final EnduranceMetric metric;
  final double value;

  @override
  bool? get isEasy => null;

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
