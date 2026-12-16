import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../data/plan_repository.dart';
import 'appearance_controller.dart';
import 'history_tab.dart';
import 'workouts_tab.dart';

/// Ekran główny z zakładkami: treningi i historia.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.plans,
    required this.samples,
    required this.history,
    required this.appearance,
  });

  final EditablePlanRepository plans;
  final PlanRepository samples;
  final HistoryRepository history;
  final AppearanceController appearance;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Zakładka powstaje przy każdym przełączeniu, więc historia zawsze
      // zawiera ostatnio zapisany trening.
      body: _tab == 0
          ? WorkoutsTab(
              plans: widget.plans,
              samples: widget.samples,
              history: widget.history,
              appearance: widget.appearance,
            )
          : HistoryTab(history: widget.history),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Divider(indent: 0),
          NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (tab) => setState(() => _tab = tab),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.fitness_center_rounded),
                label: 'Treningi',
              ),
              NavigationDestination(
                icon: Icon(Icons.history_rounded),
                label: 'Historia',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
