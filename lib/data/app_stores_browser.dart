import 'dart:async';

import 'app_stores.dart';
import 'indexed_db_store.dart';
import 'local_storage_store.dart';
import 'spare_store.dart';

/// Magazyny jednej bazy IndexedDB w przeglądarce.
AppStores openAppStores() {
  final database = BrowserDatabase('planer_treningow', AppStores.names);
  // Bez zgody przeglądarka może usunąć dane, gdy zabraknie miejsca.
  unawaited(askToKeepData());
  IndexedDbStore store(String name) => IndexedDbStore(database, name);
  return AppStores(
    plans: store(AppStores.plansName),
    history: store(AppStores.historyName),
    unfinished: SpareStore(
      store(AppStores.unfinishedName),
      spare: const LocalStorageStore('planer/${AppStores.unfinishedName}'),
    ),
    settings: store(AppStores.settingsName),
    clients: store(AppStores.clientsName),
  );
}
