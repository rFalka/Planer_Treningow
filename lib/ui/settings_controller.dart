import 'package:material_ui/material_ui.dart';

import '../data/settings_repository.dart';
import '../domain/app_settings.dart';
import '../domain/errors.dart';

/// Bieżące ustawienia. Zmiana od razu odświeża całą aplikację i trafia na
/// dysk.
class SettingsController extends ChangeNotifier {
  SettingsController(this._repository, [this._current = const AppSettings()]);

  /// Wczytuje zapisane ustawienia. Uszkodzony plik nie może zablokować
  /// startu aplikacji, więc zostają wtedy domyślne.
  static Future<SettingsController> load(SettingsRepository repository) async {
    try {
      return SettingsController(repository, await repository.load());
    } on AppException {
      return SettingsController(repository);
    }
  }

  final SettingsRepository _repository;
  AppSettings _current;

  AppSettings get current => _current;

  /// Może zgłosić [AppException], gdy zapis się nie uda. Ustawienia i tak się
  /// zmieniają, tylko nie przetrwają zamknięcia aplikacji.
  Future<void> change(AppSettings settings) async {
    if (settings == _current) return;
    _current = settings;
    notifyListeners();
    await _repository.save(settings);
  }
}

/// Udostępnia ustawienia wszystkim ekranom, bez przekazywania ich przez
/// każdy konstruktor. Zmiana ustawień odświeża ekrany, które z nich korzystają.
class SettingsScope extends InheritedNotifier<SettingsController> {
  const SettingsScope({
    super.key,
    required SettingsController controller,
    required super.child,
  }) : super(notifier: controller);

  /// Ustawienia albo `null` poza aplikacją, np. w teście jednego ekranu.
  static SettingsController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SettingsScope>()?.notifier;

  /// Bieżące ustawienia bez śledzenia zmian, np. w obsłudze przycisku.
  static AppSettings? read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SettingsScope>()?.notifier?.current;

  static SettingsController of(BuildContext context) =>
      maybeOf(context) ??
      (throw FlutterError('Brak SettingsScope nad ekranem.'));
}
