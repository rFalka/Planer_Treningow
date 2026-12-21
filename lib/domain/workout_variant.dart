/// Odmiana treningu względem planu. Zwykły trening nie ma odmiany.
enum WorkoutVariant {
  /// Lżejszy tydzień: mniej serii, RIR o 2 wyżej, bez izolacji.
  lighter('lżejszy tydzień'),

  /// Taper przed testem: mniej serii, te same powtórzenia i RIR.
  taper('taper'),

  /// Ostatnie dni przed testem: bardzo lekko.
  finalDays('lekko przed testem'),

  /// Dzień testu: podejścia albo seria do upadku.
  test('test');

  const WorkoutVariant(this.label);

  /// Dopisek do nazwy treningu, np. „lżejszy tydzień”.
  final String label;

  /// Czy trening miał celowo mniej pracy niż w planie. Sygnały zastoju
  /// i spadku go pomijają.
  bool get isReduced => this != test;
}
