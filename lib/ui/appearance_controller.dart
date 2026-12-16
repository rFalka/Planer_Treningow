import 'package:flutter/foundation.dart';

import '../data/appearance_repository.dart';
import '../domain/appearance.dart';
import '../domain/errors.dart';

/// Bieżący wygląd. Zmiana od razu odświeża całą aplikację i trafia na dysk.
class AppearanceController extends ChangeNotifier {
  AppearanceController(this._repository, [this._current = const Appearance()]);

  /// Wczytuje zapisany wygląd. Uszkodzony plik nie może zablokować startu
  /// aplikacji, więc zostaje wtedy wygląd domyślny.
  static Future<AppearanceController> load(
    AppearanceRepository repository,
  ) async {
    try {
      return AppearanceController(repository, await repository.load());
    } on AppException {
      return AppearanceController(repository);
    }
  }

  final AppearanceRepository _repository;
  Appearance _current;

  Appearance get current => _current;

  /// Może zgłosić [AppException], gdy zapis się nie uda. Wygląd i tak się
  /// zmienia, tylko nie przetrwa zamknięcia aplikacji.
  Future<void> change(Appearance appearance) async {
    if (appearance == _current) return;
    _current = appearance;
    notifyListeners();
    await _repository.save(appearance);
  }
}
