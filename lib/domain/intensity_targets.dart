import 'errors.dart';
import 'heart_rate_zones.dart';
import 'intensity.dart';
import 'language.dart';

/// Wartości ćwiczącego, z których intensywność z planu zamienia się na
/// liczby widoczne na zegarku i sprzęcie.
class IntensityTargets {
  const IntensityTargets({this.zones, this.thresholdPower});

  static const minPower = 50;
  static const maxPower = 700;

  /// `null`, gdy nie podano stref.
  final HeartRateZones? zones;

  /// Moc progowa (FTP) w watach; `null`, gdy jej nie podano.
  final int? thresholdPower;

  /// Sprawdza wpisaną moc progową i ją zwraca.
  static int checkPower(int power) => power < minPower || power > maxPower
      ? throw ValidationException(
          tr(
            'Moc progowa: podaj od $minPower do $maxPower W.',
            'Threshold power: enter $minPower to $maxPower W.',
          ),
        )
      : power;

  /// Np. „114–133 ud./min” albo „225 W”; `null`, gdy nie ma z czego tego
  /// policzyć albo plan sam podaje dokładną wartość.
  String? describe(Intensity? intensity) {
    if (intensity is ThresholdIntensity) {
      final power = thresholdPower;
      return power == null ? null : '${intensity.wattsFor(power)} W';
    }
    final range = zones?.describe(intensity);
    return range == null ? null : formatHeartRate(range);
  }
}
