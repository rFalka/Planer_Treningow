import 'language.dart';

/// Schody ruchome z siłowni: wysokość stopnia i tempo na kolejnych poziomach.
///
/// Dane pochodzą ze specyfikacji producentów; źródła są
/// w `docs/schody-przewyzszenie.md`. Między podanymi poziomami tempo liczy
/// się proporcjonalnie, więc przewyższenie z samego poziomu jest przybliżone.
/// Dokładne daje dopiero liczba kroków na minutę z ekranu maszyny.
enum StairMachine {
  technogymClimb(
    'Technogym Climb (Excite 1000, Artis, Live)',
    stepMeters: 0.206,
    pace: {1: 24, 12: 106, 30: 165},
  ),
  stairMaster(
    'StairMaster Gauntlet, StepMill, 8G',
    stepMeters: 0.203,
    pace: {1: 24, 20: 162},
  ),
  stairMaster10('StairMaster 10G', stepMeters: 0.203, pace: {1: 24, 25: 190}),
  matrixClimbMill(
    'Matrix ClimbMill (Endurance, C3x, C7x)',
    stepMeters: 0.203,
    pace: {1: 24, 25: 162},
  ),
  matrixC50('Matrix ClimbMill C50', stepMeters: 0.143, pace: {1: 24, 25: 137}),
  lifeFitness(
    'Life Fitness PowerMill',
    stepMeters: 0.19,
    pace: {0: 12, 25: 185},
  ),
  starTrac('Star Trac StairClimber', stepMeters: 0.2, pace: {1: 24, 25: 190}),
  precor('Precor StairClimber', stepMeters: 0.2),
  other(null, stepMeters: 0.2);

  const StairMachine(
    this._name, {
    required this.stepMeters,
    this.pace = const {},
  });

  final String? _name;

  /// Wysokość jednego stopnia w metrach.
  final double stepMeters;

  /// Znane kroki na minutę na poziomach, od najniższego. Puste, gdy
  /// producent ich nie podaje: wtedy przewyższenie wymaga kroków z ekranu.
  final Map<int, int> pace;

  String get label => _name ?? tr('Inne schody', 'Other stairs');

  /// Czy z samego poziomu da się oszacować tempo.
  bool get knowsPace => pace.isNotEmpty;

  /// Zakres poziomów, np. „poziomy 1–20”. Pomaga rozpoznać model po ekranie
  /// maszyny.
  String? get levels => knowsPace
      ? tr(
          'poziomy ${pace.keys.first}–${pace.keys.last}',
          'levels ${pace.keys.first}–${pace.keys.last}',
        )
      : null;

  /// Przybliżone kroki na minutę na poziomie [level]; `null`, gdy nieznane.
  double? stepsPerMinuteAt(double level) {
    if (!knowsPace) return null;
    final levels = pace.keys.toList();
    if (level <= levels.first) return pace[levels.first]!.toDouble();
    for (var index = 1; index < levels.length; index++) {
      final (from, to) = (levels[index - 1], levels[index]);
      if (level > to) continue;
      final share = (level - from) / (to - from);
      return pace[from]! + share * (pace[to]! - pace[from]!);
    }
    return pace[levels.last]!.toDouble();
  }

  /// Przewyższenie w metrach po [minutes] minutach w tempie [stepsPerMinute].
  double climb({required double stepsPerMinute, required double minutes}) =>
      stepsPerMinute * minutes * stepMeters;
}
