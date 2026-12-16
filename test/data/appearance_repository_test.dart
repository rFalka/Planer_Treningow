import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/data/appearance_repository.dart';
import 'package:planer_treningow/data/json_file_store.dart';
import 'package:planer_treningow/domain/appearance.dart';
import 'package:planer_treningow/domain/errors.dart';

void main() {
  late Directory directory;
  late AppearanceRepository repository;

  setUp(() {
    final temporary = Directory.systemTemp.createTempSync('wyglad_');
    addTearDown(() => temporary.deleteSync(recursive: true));
    directory = Directory('${temporary.path}/wyglad');
    repository = FileAppearanceRepository(JsonFileStore(() async => directory));
  });

  test('przed pierwszym wyborem wygląd jest domyślny', () async {
    expect(await repository.load(), const Appearance());
  });

  test('pamięta ostatni wybór', () async {
    const chosen = Appearance(
      style: AppStyle.sand,
      actions: AccentColor.violet,
      timer: AccentColor.mint,
    );
    await repository.save(const Appearance(style: AppStyle.black));
    await repository.save(chosen);
    expect(await repository.load(), chosen);

    await repository.save(chosen.withStyle(null));
    expect((await repository.load()).followsSystem, isTrue);
  });

  test('nieznana nazwa daje wartość domyślną', () {
    expect(
      appearanceFromJson({'style': 'neon', 'actions': 'złoty', 'timer': 'red'}),
      const Appearance(timer: AccentColor.red),
    );
  });

  test('uszkodzony plik zgłasza błąd', () async {
    directory.createSync(recursive: true);
    File('${directory.path}/wyglad.json').writeAsStringSync('{');
    expect(repository.load(), throwsA(isA<StorageException>()));
  });
}
