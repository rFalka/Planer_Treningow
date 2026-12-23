import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data/app_stores.dart';
import 'data/client_repository.dart';
import 'data/history_repository.dart';
import 'data/plan_repository.dart';
import 'data/settings_repository.dart';
import 'ui/app.dart';
import 'ui/browser.dart';
import 'ui/settings_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // W przeglądarce dźwięk końca przerwy wymaga wcześniejszego dotknięcia.
  prepareBrowserSignal();
  // Pliki na Androidzie i Windows, baza IndexedDB w przeglądarce.
  final stores = openAppStores();
  // Wygląd wczytuje się przed pierwszym ekranem, żeby nie mignął inny motyw.
  final settings = await SettingsController.load(
    StoredSettingsRepository(stores.settings),
  );
  runApp(
    PlannerApp(
      plans: StoredPlanRepository(stores.plans),
      samples: AssetPlanRepository(rootBundle),
      history: StoredHistoryRepository(
        stores.history,
        unfinished: stores.unfinished,
      ),
      clients: StoredClientRepository(stores.clients),
      settings: settings,
    ),
  );
}
