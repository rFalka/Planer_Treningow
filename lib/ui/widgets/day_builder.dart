import 'dart:async';

import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

/// Buduje treść zależną od dzisiejszej daty i odświeża ją, gdy dzień się
/// zmieni: o północy albo po powrocie do aplikacji następnego dnia.
///
/// Telefon potrafi trzymać aplikację w tle przez wiele dni. Bez tego taper,
/// dzień testu i lżejszy tydzień zostałyby z dnia, w którym ją otwarto.
class DayBuilder extends StatefulWidget {
  const DayBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  State<DayBuilder> createState() => _DayBuilderState();
}

class _DayBuilderState extends State<DayBuilder> {
  late final AppLifecycleListener _lifecycle;
  late DateTime _shown;
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    _shown = clock.now();
    _waitForMidnight();
    // W uśpionym telefonie zegar odliczający do północy stoi.
    _lifecycle = AppLifecycleListener(onResume: _refresh);
  }

  @override
  void dispose() {
    _midnight?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  void _waitForMidnight() {
    _midnight?.cancel();
    final now = clock.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    // Zapas na niedokładność zegara, żeby nie obudzić się tuż przed północą.
    _midnight = Timer(
      tomorrow.difference(now) + const Duration(seconds: 1),
      _refresh,
    );
  }

  void _refresh() {
    final now = clock.now();
    _waitForMidnight();
    if (DateUtils.isSameDay(now, _shown)) return;
    setState(() => _shown = now);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, clock.now());
}
