import 'errors.dart';
import 'formatting.dart';
import 'language.dart';

/// Wielkość, którą pokazuje sprzęt. Po niej widać postęp: ta sama
/// intensywność przy większej prędkości, mocy albo wyższym poziomie.
enum EnduranceMetric {
  /// km/h
  speed,

  /// Poziom ustawiony na maszynie.
  level,

  /// Waty.
  power,

  /// Sekundy na 500 m; mniej znaczy szybciej.
  split;

  /// Nazwa pola w formularzu wyniku.
  String get label => switch (this) {
    speed => tr('Prędkość (km/h)', 'Speed (km/h)'),
    level => tr('Poziom', 'Level'),
    power => tr('Moc (W)', 'Power (W)'),
    split => tr('Czas na 500 m', 'Time per 500 m'),
  };

  /// Wartość z jednostką, np. „10,5 km/h” albo „2:05/500 m”.
  String format(double value) => switch (this) {
    speed => '${formatNumber(value)} km/h',
    level => tr('poziom ${value.round()}', 'level ${value.round()}'),
    power => '${value.round()} W',
    split => '${formatSplit(value)}/500 m',
  };

  /// Sama wartość do pola formularza, np. „2:05”.
  String formatPlain(double value) => switch (this) {
    split => formatSplit(value),
    speed => formatNumber(value),
    level || power => '${value.round()}',
  };

  /// Czyta wartość z pola formularza i pilnuje granic.
  double parse(String text) {
    final value = this == split
        ? _parseSplit(text)
        : double.tryParse(text.trim().replaceFirst(',', '.'));
    if (value == null) {
      throw ValidationException(
        this == split
            ? tr(
                '$label: wpisz minuty i sekundy, np. 2:05.',
                '$label: enter minutes and seconds, e.g. 2:05.',
              )
            : tr('$label: wpisz liczbę.', '$label: enter a number.'),
      );
    }
    return check(value);
  }

  /// Zwraca [value], gdy mieści się w granicach, które mają sens na
  /// siłowni. Większa liczba to literówka.
  double check(double value) {
    final (min, max) = switch (this) {
      speed => (0.5, 45.0),
      level => (1.0, 50.0),
      power => (1.0, 2500.0),
      split => (60.0, 900.0),
    };
    if (!(value >= min && value <= max)) {
      throw ValidationException(
        tr(
          '$label: podaj od ${formatPlain(min)} do ${formatPlain(max)}.',
          '$label: enter ${formatPlain(min)} to ${formatPlain(max)}.',
        ),
      );
    }
    return value;
  }

  static double? _parseSplit(String text) {
    final match = _split.firstMatch(text.trim().replaceFirst(',', '.'));
    return match == null
        ? null
        : int.parse(match.group(1)!) * 60 + double.parse(match.group(2)!);
  }

  static final _split = RegExp(r'^(\d{1,2}):([0-5]\d(?:\.\d)?)$');
}

/// Czas na 500 m, np. „2:05” albo „1:58,5”. Od 100 minut ma też godziny, np.
/// „3:03:06,7” w półmaratonie.
String formatSplit(double seconds) {
  final tenths = (seconds * 10).round();
  final minutes = tenths ~/ 600;
  final rest = tenths % 600;
  final part = rest % 10 == 0 ? '' : '$decimalSeparator${rest % 10}';
  return [
    if (minutes < 100)
      '$minutes'
    else ...[
      '${minutes ~/ 60}',
      _twoDigits(minutes % 60),
    ],
    '${_twoDigits(rest ~/ 10)}$part',
  ].join(':');
}

String _twoDigits(int value) => value.toString().padLeft(2, '0');

/// Sprzęt do treningu wytrzymałościowego.
enum EnduranceEquipment {
  treadmill('Bieżnia', 'Treadmill', EnduranceMetric.speed),
  stairs('Schody', 'Stair climber', EnduranceMetric.level),
  airBike('AirBike', 'AirBike', EnduranceMetric.power),
  bike('Rower', 'Bike', EnduranceMetric.power),
  rower('Wioślarz', 'Rowing machine', EnduranceMetric.split),
  skiErg('SkiErg', 'SkiErg', EnduranceMetric.split),

  /// Cokolwiek innego, np. bieg w terenie: zapisuje się samo RPE.
  other('Inny', 'Other', null);

  const EnduranceEquipment(this._polish, this._english, this.metric);

  final String _polish;
  final String _english;

  /// Co ćwiczący wpisuje po treningu; `null`, gdy tylko RPE.
  final EnduranceMetric? metric;

  String get label => tr(_polish, _english);

  /// Czy sprzęt ma nachylenie.
  bool get hasIncline => this == treadmill;
}
