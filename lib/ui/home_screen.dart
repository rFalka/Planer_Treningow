import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../data/plan_repository.dart';
import 'history_tab.dart';
import 'workouts_tab.dart';

/// Ekran główny z zakładkami: treningi i historia.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.plans, required this.history});

  final PlanRepository plans;
  final HistoryRepository history;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_tab == 0 ? 'Treningi' : 'Historia')),
      // Zakładka powstaje przy każdym przełączeniu, więc historia zawsze
      // zawiera ostatnio zapisany trening.
      body: _tab == 0
          ? WorkoutsTab(plans: widget.plans, history: widget.history)
          : HistoryTab(history: widget.history),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (tab) => setState(() => _tab = tab),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.fitness_center),
            label: 'Treningi',
          ),
          NavigationDestination(icon: Icon(Icons.history), label: 'Historia'),
        ],
      ),
    );
  }
}
