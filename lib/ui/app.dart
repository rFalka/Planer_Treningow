import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../data/plan_repository.dart';
import 'home_screen.dart';

/// Korzeń aplikacji. Dostaje repozytoria z zewnątrz, dzięki czemu testy mogą
/// podstawić własne.
class PlannerApp extends StatelessWidget {
  const PlannerApp({super.key, required this.plans, required this.history});

  final PlanRepository plans;
  final HistoryRepository history;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Planer Treningów',
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      locale: const Locale('pl'),
      supportedLocales: const [Locale('pl')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      scrollBehavior: const _SwipeWithMouse(),
      debugShowCheckedModeBanner: false,
      home: HomeScreen(plans: plans, history: history),
    );
  }

  ThemeData _theme(Brightness brightness) {
    final colors = ColorScheme.fromSeed(
      seedColor: const Color(0xFF7A7F0A),
      brightness: brightness,
    );
    return ThemeData(
      colorScheme: colors,
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: colors.surfaceContainer,
      ),
      inputDecorationTheme: const InputDecorationThemeData(
        border: OutlineInputBorder(),
        isDense: true,
      ),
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
