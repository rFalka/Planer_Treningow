import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'data/appearance_repository.dart';
import 'data/history_repository.dart';
import 'data/json_file_store.dart';
import 'data/plan_repository.dart';
import 'ui/app.dart';
import 'ui/appearance_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Wygląd wczytuje się przed pierwszym ekranem, żeby nie mignął inny motyw.
  final appearance = await AppearanceController.load(
    FileAppearanceRepository(JsonFileStore(() => _dataDirectory('wyglad'))),
  );
  runApp(
    PlannerApp(
      plans: FilePlanRepository(JsonFileStore(() => _dataDirectory('plany'))),
      samples: AssetPlanRepository(rootBundle),
      history: FileHistoryRepository(
        JsonFileStore(() => _dataDirectory('historia')),
        unfinished: JsonFileStore(() => _dataDirectory('trening-w-toku')),
      ),
      appearance: appearance,
    ),
  );
}

Future<Directory> _dataDirectory(String name) async {
  final support = await getApplicationSupportDirectory();
  return Directory('${support.path}/$name');
}
