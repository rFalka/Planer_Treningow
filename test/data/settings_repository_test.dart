import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/settings_repository.dart';
import 'package:planer_treningow/data/json_file_store.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/errors.dart';

void main() {
  late Directory directory;
  late SettingsRepository repository;

  setUp(() {
    final temporary = Directory.systemTemp.createTempSync('wyglad_');
    addTearDown(() => temporary.deleteSync(recursive: true));
    directory = Directory('${temporary.path}/wyglad');
    repository = FileSettingsRepository(JsonFileStore(() async => directory));
  });

  test('przed pierwszym wyborem wygląd jest domyślny', () async {
    expect(await repository.load(), const AppSettings());
  });

  test('pamięta ostatni wybór', () async {
    const chosen = AppSettings(
      style: AppStyle.sand,
      actions: AccentColor.violet,
      timer: AccentColor.mint,
      keepScreenOn: false,
      authorName: 'Jan Kubasiak',
    );
    await repository.save(const AppSettings(style: AppStyle.black));
    await repository.save(chosen);
    expect(await repository.load(), chosen);

    await repository.save(chosen.withStyle(null));
    expect((await repository.load()).followsSystem, isTrue);
  });

  test('plik z wersji 0.1.4 nie ma ustawienia ekranu', () {
    expect(
      settingsFromJson({'actions': 'green', 'timer': 'blue'}),
      const AppSettings(actions: AccentColor.green),
    );
  });

  test('nieznana nazwa daje wartość domyślną', () {
    expect(
      settingsFromJson({'style': 'neon', 'actions': 'złoty', 'timer': 'red'}),
      const AppSettings(timer: AccentColor.red),
    );
  });

  test('uszkodzony plik zgłasza błąd', () async {
    directory.createSync(recursive: true);
    File('${directory.path}/wyglad.json').writeAsStringSync('{');
    expect(repository.load(), throwsA(isA<StorageException>()));
  });
}
