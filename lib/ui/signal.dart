/// Sygnały odliczania. Różnią się długością, żeby dało się je odróżnić bez
/// patrzenia na telefon.
enum Signal {
  /// Ostatnie trzy sekundy przygotowania.
  tick,

  /// Początek ćwiczenia po przygotowaniu.
  start,

  /// Koniec ćwiczenia albo przerwy.
  end,
}
