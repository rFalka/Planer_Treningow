import 'language.dart';

/// Odmiana treningu względem planu. Zwykły trening nie ma odmiany.
enum WorkoutVariant {
  /// Lżejszy tydzień: mniej serii, RIR o 2 wyżej, bez izolacji.
  lighter('lżejszy tydzień', 'deload week'),

  /// Deload rozpisany w planie jako osobny blok.
  deload('deload', 'planned deload'),

  /// Taper przed testem: mniej serii, te same powtórzenia i RIR.
  taper('taper', 'taper'),

  /// Ostatnie dni przed testem: bardzo lekko.
  finalDays('lekko przed testem', 'light before the test'),

  /// Dzień testu: podejścia albo seria do upadku.
  test('test', 'test');

  const WorkoutVariant(this._polish, this._english);

  final String _polish;
  final String _english;

  /// Dopisek do nazwy treningu, np. „lżejszy tydzień”.
  String get label => tr(_polish, _english);

  /// Czy trening miał celowo mniej pracy niż w planie. Sygnały zastoju
  /// i spadku go pomijają.
  bool get isReduced => this != test;
}
