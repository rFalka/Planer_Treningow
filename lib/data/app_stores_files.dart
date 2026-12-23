import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'app_stores.dart';
import 'json_file_store.dart';

/// Katalogi z plikami JSON w folderze danych, który podaje system.
AppStores openAppStores() {
  JsonFileStore folder(String name) => JsonFileStore(() async {
    final support = await getApplicationSupportDirectory();
    return Directory('${support.path}/$name');
  });
  return AppStores(
    plans: folder(AppStores.plansName),
    history: folder(AppStores.historyName),
    unfinished: folder(AppStores.unfinishedName),
    settings: folder(AppStores.settingsName),
    clients: folder(AppStores.clientsName),
  );
}
