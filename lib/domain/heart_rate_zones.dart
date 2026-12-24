import 'errors.dart';
import 'intensity.dart';
import 'language.dart';

/// Strefy tętna ćwiczącego, wspólne dla wszystkich planów.
///
/// Granice liczą się od tętna maksymalnego (50, 60, 70, 80 i 90%) albo są
/// przepisane z zegarka, bo ten bywa ustawiony inaczej.
class HeartRateZones {
  HeartRateZones(this.max, List<int> starts, {this.threshold})
    : starts = List.unmodifiable(starts) {
    if (max < minMax || max > maxMax) {
      throw ValidationException(
        tr(
          'Tętno maksymalne: podaj od $minMax do $maxMax.',
          'Maximum heart rate: enter $minMax to $maxMax.',
        ),
      );
    }
    final limits = [...starts, max];
    for (var zone = 1; zone < limits.length; zone++) {
      if (limits[zone] <= limits[zone - 1]) {
        throw ValidationException(
          tr(
            'Granice stref muszą rosnąć: Z1 najniżej, a tętno maksymalne '
                'najwyżej.',
            'Zone limits must increase: Z1 the lowest and the maximum heart '
                'rate the highest.',
          ),
        );
      }
    }
    if (starts.length != count || starts.first < 30) {
      throw ValidationException(
        tr(
          'Podaj dolne granice stref od Z1 do Z5.',
          'Enter the lower limits of zones Z1 to Z5.',
        ),
      );
    }
  }

  HeartRateZones.fromMax(int max) : this(max, startsFor(max));

  /// Dolne granice stref liczone od tętna maksymalnego.
  static List<int> startsFor(int max) => [
    for (final share in _shares) (max * share / 100).round(),
  ];

  static const count = 5;

  /// Tętno spoczynkowe, gdy nikt go nie zmierzył. Prawdziwe różni się między
  /// ludźmi, ale przy mocnym wysiłku prawie nie wpływa to na wynik.
  static const usualResting = 60;

  static const minMax = 100;
  static const maxMax = 230;
  static const _shares = [50, 60, 70, 80, 90];

  /// Tętno maksymalne w uderzeniach na minutę.
  final int max;

  /// Dolne granice stref od Z1 do Z5.
  final List<int> starts;

  /// Próg mleczanowy, od którego zegarek policzył granice; `null`, gdy liczą
  /// się od tętna maksymalnego. Czas w jednych i drugich strefach to nie to
  /// samo.
  final int? threshold;

  /// Czy granice są przepisane z zegarka, a nie policzone.
  bool get isCustom {
    final computed = startsFor(max);
    for (final (index, start) in starts.indexed) {
      if (start != computed[index]) return true;
    }
    return false;
  }

  /// Najniższe tętno, które jest już co najmniej 90% maksymalnego.
  int get nearMax => (max * 9 / 10).ceil();

  /// Strefa, w której jest tętno [beats]; 0 poniżej Z1.
  int zoneOf(int beats) => starts.where((start) => beats >= start).length;

  /// Zakres tętna w strefie [zone], np. „114–133” dla Z2 przy 190.
  String rangeOf(int zone) =>
      '${starts[zone - 1]}–${zone == count ? max : starts[zone]}';

  /// Tętno dla [intensity], np. „114–133” albo „133”; `null`, gdy zapis nie
  /// mówi o tętnie.
  String? describe(Intensity? intensity) => switch (intensity) {
    ZoneIntensity(:final zone) => rangeOf(zone),
    HeartRateIntensity(:final percent) => '${(max * percent / 100).round()}',
    TargetIntensity() || ExactIntensity() || null => null,
  };

  @override
  bool operator ==(Object other) =>
      other is HeartRateZones &&
      other.max == max &&
      other.threshold == threshold &&
      other.starts.join(',') == starts.join(',');

  @override
  int get hashCode => Object.hash(max, threshold, Object.hashAll(starts));
}

/// Tętno z jednostką, np. „114–133 ud./min”.
String formatHeartRate(String range) => tr('$range ud./min', '$range bpm');
