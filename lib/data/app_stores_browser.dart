import 'dart:async';

import 'app_stores.dart';
import 'indexed_db_store.dart';

/// Magazyny jednej bazy IndexedDB w przeglądarce.
AppStores openAppStores() {
  final database = BrowserDatabase('planer_treningow', AppStores.names);
  // Bez zgody przeglądarka może usunąć dane, gdy zabraknie miejsca.
  unawaited(askToKeepData());
  IndexedDbStore store(String name) => IndexedDbStore(database, name);
  return AppStores(
    plans: store(AppStores.plansName),
    history: store(AppStores.historyName),
    unfinished: store(AppStores.unfinishedName),
    settings: store(AppStores.settingsName),
  );
}
