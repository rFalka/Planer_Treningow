import 'json_store.dart';

export 'app_stores_files.dart'
    if (dart.library.js_interop) 'app_stores_browser.dart';

/// Miejsca zapisu danych aplikacji.
///
/// Funkcja `openAppStores()` pochodzi z pliku dobranego do platformy: na
/// Androidzie i Windows daje katalogi z plikami, w przeglądarce magazyny
/// IndexedDB. Reszta aplikacji widzi tylko [JsonStore].
class AppStores {
  const AppStores({
    required this.plans,
    required this.history,
    required this.unfinished,
    required this.settings,
    required this.clients,
  });

  final JsonStore plans;
  final JsonStore history;

  /// Trening w toku, zapisany na wypadek zamknięcia aplikacji.
  final JsonStore unfinished;
  final JsonStore settings;

  /// Podopieczni trenera z wynikami.
  final JsonStore clients;

  // Nazwy z pierwszej wersji na Androida. Katalogi na dysku i magazyny
  // w przeglądarce nazywają się tak samo.
  static const plansName = 'plany';
  static const historyName = 'historia';
  static const unfinishedName = 'trening-w-toku';
  static const settingsName = 'wyglad';
  static const clientsName = 'podopieczni';

  static const names = [
    plansName,
    historyName,
    unfinishedName,
    settingsName,
    clientsName,
  ];
}
