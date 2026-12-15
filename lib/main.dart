import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'data/history_repository.dart';
import 'data/json_file_store.dart';
import 'data/plan_repository.dart';
import 'ui/app.dart';

void main() {
  runApp(
    PlannerApp(
      plans: AssetPlanRepository(rootBundle),
      history: FileHistoryRepository(
        JsonFileStore(() => _dataDirectory('historia')),
      ),
    ),
  );
}

Future<Directory> _dataDirectory(String name) async {
  final support = await getApplicationSupportDirectory();
  return Directory('${support.path}/$name');
}
