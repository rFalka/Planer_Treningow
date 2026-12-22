import 'errors.dart';
import 'formatting.dart';
import 'language.dart';

/// Ciężary sztang w kilogramach; pierwsza wybrana jest [standardBar].
const barWeights = [10.0, 15.0, 20.0, 25.0];
const standardBar = 20.0;

/// Talerze spotykane na siłowniach, od najcięższego.
const standardPlates = [25.0, 20.0, 15.0, 10.0, 5.0, 2.5, 1.25];

/// Sztanga z talerzami: tyle samo na każdej stronie.
class LoadedBar {
  const LoadedBar({required this.barKg, required this.platesPerSide});

  final double barKg;

  /// Talerze na jednej stronie, od najcięższego, czyli od środka sztangi.
  final List<double> platesPerSide;

  /// Wszystko razem: sztanga i obie strony.
  double get totalKg => roundWeight(
    barKg + 2 * platesPerSide.fold(0.0, (sum, plate) => sum + plate),
  );

  /// Talerze na jednej stronie z liczbą sztuk, np. `(25, 2)`.
  List<(double, int)> get counted => [
    for (final plate in platesPerSide.toSet())
      (plate, platesPerSide.where((other) => other == plate).length),
  ];
}

/// Jak złożyć ciężar: dokładnie albo najbliżej, jak się da.
typedef PlateSolution = ({
  /// Dokładny ciężar; `null`, gdy z tych talerzy się nie da.
  LoadedBar? exact,

  /// Najcięższe ustawienie lżejsze od szukanego.
  LoadedBar? lighter,

  /// Najlżejsze ustawienie cięższe od szukanego.
  LoadedBar? heavier,
});

/// Dobiera talerze do sztangi.
///
/// Zachłanne branie największego talerza myli się, gdy jakiegoś brakuje:
/// z 25, 20 i 10 kg na 30 kg wzięłoby 25 i utknęło, a 20 + 10 pasuje.
/// Dlatego kalkulator sprawdza wszystkie sumy i bierze tę z najmniejszą
/// liczbą talerzy.
class PlateCalculator {
  PlateCalculator({required this.barKg, required Iterable<double> plates})
    : plates = plates.toSet().toList()..sort((a, b) => b.compareTo(a));

  final double barKg;

  /// Dostępne talerze, od najcięższego. Każdego jest dowolna liczba par.
  final List<double> plates;

  /// Najcięższa sztanga, jaką liczy kalkulator.
  static const maxTotalKg = 1000.0;

  /// Sumy liczą się w setnych kilograma, bo na ułamkach dziesiętnych
  /// porównania zawodzą.
  static const _unitsPerKg = 100;

  static int _units(double kilograms) => (kilograms * _unitsPerKg).round();

  /// Talerze dla ciężaru [totalKg] razem ze sztangą.
  PlateSolution solve(double totalKg) {
    if (totalKg > maxTotalKg) {
      final max = formatWeight(maxTotalKg);
      throw ValidationException(
        tr('Wpisz ciężar do $max kg.', 'Enter a weight up to $max kg.'),
      );
    }
    if (totalKg < barKg) {
      return (exact: null, lighter: null, heavier: _load(const []));
    }
    // Sumy par, a nie jednej strony: dzielenie na pół gubiłoby nieparzystą
    // setną.
    final target = _units(totalKg - barKg);
    if (plates.isEmpty) {
      final empty = _load(const []);
      return target == 0
          ? (exact: empty, lighter: null, heavier: null)
          : (exact: null, lighter: empty, heavier: null);
    }
    final pairs = [for (final plate in plates) _units(plate) * 2];
    final limit = target + pairs.first;
    final fewest = _fewestPairs(pairs, limit);
    LoadedBar? at(int? units) =>
        units == null ? null : _load(_platesFor(units, pairs, fewest));
    if (fewest[target] != null) {
      return (exact: at(target), lighter: null, heavier: null);
    }
    int? lighter = target;
    while (lighter! > 0 && fewest[lighter] == null) {
      lighter--;
    }
    int? heavier = target;
    while (heavier! < limit && fewest[heavier] == null) {
      heavier++;
    }
    return (exact: null, lighter: at(lighter), heavier: at(heavier));
  }

  /// Dla każdej sumy do [limit] najmniejsza liczba par; `null`, gdy tej sumy
  /// nie da się złożyć.
  static List<int?> _fewestPairs(List<int> pairs, int limit) {
    final fewest = List<int?>.filled(limit + 1, null)..[0] = 0;
    for (var sum = 1; sum <= limit; sum++) {
      for (final pair in pairs) {
        if (pair > sum) continue;
        final rest = fewest[sum - pair];
        final best = fewest[sum];
        if (rest != null && (best == null || rest + 1 < best)) {
          fewest[sum] = rest + 1;
        }
      }
    }
    return fewest;
  }

  /// Przy tej samej liczbie talerzy wygrywa zestaw z cięższym na początku:
  /// 25 + 15, a nie 20 + 20.
  List<double> _platesFor(int sum, List<int> pairs, List<int?> fewest) {
    final chosen = <double>[];
    var left = sum;
    while (left > 0) {
      final index = pairs.indexWhere(
        (pair) => pair <= left && fewest[left - pair] == fewest[left]! - 1,
      );
      chosen.add(plates[index]);
      left -= pairs[index];
    }
    return chosen;
  }

  LoadedBar _load(List<double> perSide) =>
      LoadedBar(barKg: barKg, platesPerSide: perSide);
}
