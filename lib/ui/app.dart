import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../data/plan_repository.dart';
import 'file_exchange.dart';
import 'home_screen.dart';
import 'text_sharing.dart';
import 'settings_controller.dart';
import 'theme.dart';

/// Korzeń aplikacji. Dostaje repozytoria z zewnątrz, dzięki czemu testy mogą
/// podstawić własne.
class PlannerApp extends StatelessWidget {
  const PlannerApp({
    super.key,
    required this.plans,
    required this.samples,
    required this.history,
    required this.settings,
    this.files = const PickerFileExchange(),
    this.sharing = const SystemTextSharing(),
  });

  final EditablePlanRepository plans;
  final PlanRepository samples;
  final HistoryRepository history;
  final SettingsController settings;
  final FileExchange files;
  final TextSharing sharing;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: settings,
    builder: (_, _) => MaterialApp(
      title: 'Planer Treningów',
      theme: _theme(systemIsDark: false),
      darkTheme: _theme(systemIsDark: true),
      locale: const Locale('pl'),
      supportedLocales: const [Locale('pl')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      scrollBehavior: const _SwipeWithMouse(),
      debugShowCheckedModeBanner: false,
      builder: (_, child) => SettingsScope(controller: settings, child: child!),
      home: HomeScreen(
        plans: plans,
        samples: samples,
        history: history,
        files: files,
        sharing: sharing,
      ),
    ),
  );

  /// Gdy użytkownik wybrał motyw, obie wersje są takie same.
  ThemeData _theme({required bool systemIsDark}) {
    final chosen = settings.current;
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
