import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../data/client_repository.dart';
import '../data/history_repository.dart';
import '../data/plan_repository.dart';
import '../domain/language.dart';
import 'browser.dart';
import 'file_exchange.dart';
import 'home_screen.dart';
import 'results_outbox.dart';
import 'text_sharing.dart';
import 'settings_controller.dart';
import 'theme.dart';

/// Korzeń aplikacji. Dostaje repozytoria z zewnątrz, dzięki czemu testy mogą
/// podstawić własne.
class PlannerApp extends StatefulWidget {
  const PlannerApp({
    super.key,
    required this.plans,
    required this.samples,
    required this.history,
    required this.clients,
    required this.settings,
    this.files = const PickerFileExchange(),
    this.sharing = const SystemTextSharing(),
  });

  final EditablePlanRepository plans;
  final PlanRepository samples;
  final HistoryRepository history;
  final ClientRepository clients;
  final SettingsController settings;
  final FileExchange files;
  final TextSharing sharing;

  @override
  State<PlannerApp> createState() => _PlannerAppState();
}

class _PlannerAppState extends State<PlannerApp> with WidgetsBindingObserver {
  late final _outbox = ResultsOutbox(
    plans: widget.plans,
    history: widget.history,
    sharing: widget.sharing,
  );

  @override
  void initState() {
    super.initState();
    _chooseLanguage();
    widget.settings.addListener(_applyLanguage);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.settings.removeListener(_applyLanguage);
    super.dispose();
  }

  /// Zmiana języka telefonu, gdy aplikacja jest otwarta.
  @override
  void didChangeLocales(List<Locale>? locales) => _applyLanguage();

  /// Ustawia język wybrany w ustawieniach albo język telefonu. Zwraca, czy
  /// się zmienił.
  bool _chooseLanguage() {
    final system = WidgetsBinding.instance.platformDispatcher.locale;
    final language = widget.settings.current.languageFor(system.languageCode);
    setBrowserLanguage(language.code);
    final isNew = language != currentLanguage;
    currentLanguage = language;
    return isNew;
  }

  /// Teksty nie zależą od `BuildContext`, więc Flutter sam nie wie, które
  /// ekrany odświeżyć po zmianie języka. Odświeżenie wszystkich zostawia
  /// otwarte ekrany i wpisane dane na miejscu.
  void _applyLanguage() {
    if (_chooseLanguage()) _rebuild(context as Element);
  }

  static void _rebuild(Element element) {
    element
      ..markNeedsBuild()
      ..visitChildren(_rebuild);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.settings,
    builder: (_, _) => MaterialApp(
      title: 'Planer Treningów',
      theme: _theme(systemIsDark: false),
      darkTheme: _theme(systemIsDark: true),
      locale: Locale(currentLanguage.code),
      supportedLocales: [
        for (final language in Language.values) Locale(language.code),
      ],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      scrollBehavior: const _SwipeWithMouse(),
      debugShowCheckedModeBanner: false,
      builder: (_, child) => SettingsScope(
        controller: widget.settings,
        child: OutboxScope(
          outbox: _outbox,
          child: FilesScope(files: widget.files, child: child!),
        ),
      ),
      home: HomeScreen(
        plans: widget.plans,
        samples: widget.samples,
        history: widget.history,
        clients: widget.clients,
        sharing: widget.sharing,
      ),
    ),
  );

  /// Gdy użytkownik wybrał motyw, obie wersje są takie same.
  ThemeData _theme({required bool systemIsDark}) {
    final chosen = widget.settings.current;
    return buildTheme(
      chosen.styleFor(systemIsDark: systemIsDark),
      actions: chosen.actions,
      timer: chosen.timer,
    );
  }
}

/// Pozwala przesuwać ćwiczenia także myszą, co na komputerze jest domyślnie
/// wyłączone.
class _SwipeWithMouse extends MaterialScrollBehavior {
  const _SwipeWithMouse();

  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();
}
