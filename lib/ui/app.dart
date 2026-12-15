import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../data/plan_repository.dart';
import 'home_screen.dart';
import 'theme.dart';

/// Korzeń aplikacji. Dostaje repozytoria z zewnątrz, dzięki czemu testy mogą
/// podstawić własne.
class PlannerApp extends StatelessWidget {
  const PlannerApp({
    super.key,
    required this.plans,
    required this.samples,
    required this.history,
  });

  final EditablePlanRepository plans;
  final PlanRepository samples;
  final HistoryRepository history;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Planer Treningów',
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      locale: const Locale('pl'),
      supportedLocales: const [Locale('pl')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      scrollBehavior: const _SwipeWithMouse(),
      debugShowCheckedModeBanner: false,
      home: HomeScreen(plans: plans, samples: samples, history: history),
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
