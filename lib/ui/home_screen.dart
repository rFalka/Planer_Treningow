import 'package:material_ui/material_ui.dart';

import '../data/client_repository.dart';
import '../data/history_repository.dart';
import '../data/plan_repository.dart';
import '../domain/completed_workout.dart';
import '../domain/errors.dart';
import '../domain/language.dart';
import 'clients_tab.dart';
import 'text_sharing.dart';
import 'formatting.dart';
import 'progress_tab.dart';
import 'tools_tab.dart';
import 'session_screen.dart';
import 'settings_controller.dart';
import 'summary_screen.dart';
import 'widgets/leave_workout_sheet.dart';
import 'workouts_tab.dart';

/// Zakładki ekranu głównego. „Podopieczni” są ostatni, żeby po włączeniu nie
/// przesunąć pozostałych.
enum _HomeTab { workouts, progress, tools, clients }

/// Ekran główny z zakładkami: treningi, postępy, narzędzia, a u trenera także
/// podopieczni.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.plans,
    required this.samples,
    required this.history,
    required this.clients,
    required this.sharing,
  });

  final EditablePlanRepository plans;
  final PlanRepository samples;
  final HistoryRepository history;
  final ClientRepository clients;
  final TextSharing sharing;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  _HomeTab _tab = _HomeTab.workouts;

  @override
  void initState() {
    super.initState();
    // Panel z pytaniem potrzebuje gotowego ekranu pod spodem.
    WidgetsBinding.instance.addPostFrameCallback((_) => _offerUnfinished());
  }

  /// Pyta o trening przerwany zamknięciem aplikacji.
  Future<void> _offerUnfinished() async {
    final history = widget.history;
    final SavedSession? saved;
    try {
      saved = await history.loadUnfinished();
    } on AppException catch (error) {
      _showMessage(
        tr(
          'Nie udało się wczytać przerwanego treningu. ${error.message}',
          'Could not load the interrupted workout. ${error.message}',
        ),
      );
      return;
    }
    if (saved == null || !mounted) return;
    final session = saved.session;
    final choice = await showWorkoutChoiceSheet(
      context,
      title: tr('Niedokończony trening', 'Unfinished workout'),
      details:
          '${session.workout.name} · ${formatDateTime(session.startedAt)}\n'
          '${describeProgress(session)}',
      choices: const [
        WorkoutChoice.resume,
        WorkoutChoice.save,
        WorkoutChoice.discard,
      ],
      isDismissible: false,
    );
    if (!mounted) return;
    final navigator = Navigator.of(context);
    switch (choice) {
      case WorkoutChoice.resume:
        await navigator.push(SessionScreen.resume(saved, history));
      case WorkoutChoice.save:
        // Wpis powstaje raz: strona podsumowania może się budować kilka razy.
        final CompletedWorkout completed;
        try {
          completed = session.finish(saved.savedAt);
        } on AppException catch (error) {
          // Protokół przerwany w pierwszej sekundzie: nie ma czego zapisać.
          return _showMessage(error.message);
        }
        await navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => SummaryScreen(
              workout: completed,
              history: history,
              assistantEnabled: session.assistantEnabled,
            ),
          ),
        );
      case WorkoutChoice.discard:
        try {
          await history.discardUnfinished();
        } on AppException catch (error) {
          _showMessage(error.message);
        }
      case null:
      // Panel wymaga wyboru: bez niego następny trening zastąpiłby ten zapis.
    }
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final showsClients =
        SettingsScope.maybeOf(context)?.current.showsClients ?? false;
    final tabs = [
      for (final tab in _HomeTab.values)
        if (tab != _HomeTab.clients || showsClients) tab,
    ];
    // Zakładkę można wyłączyć w ustawieniach, gdy jest otwarta.
    final selected = tabs.contains(_tab) ? _tab : _HomeTab.workouts;
    return Scaffold(
      // Zakładka powstaje przy każdym przełączeniu, więc historia zawsze
      // zawiera ostatnio zapisany trening.
      body: switch (selected) {
        _HomeTab.workouts => WorkoutsTab(
          plans: widget.plans,
          samples: widget.samples,
          history: widget.history,
          clients: widget.clients,
          sharing: widget.sharing,
        ),
        _HomeTab.progress => ProgressTab(
          history: widget.history,
          plans: widget.plans,
        ),
        _HomeTab.tools => ToolsTab(
          history: widget.history,
          clients: widget.clients,
          plans: widget.plans,
          sharing: widget.sharing,
        ),
        _HomeTab.clients => ClientsTab(
          clients: widget.clients,
          plans: widget.plans,
          sharing: widget.sharing,
        ),
      },
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Divider(indent: 0),
          NavigationBar(
            selectedIndex: tabs.indexOf(selected),
            onDestinationSelected: (index) =>
                setState(() => _tab = tabs[index]),
            destinations: [for (final tab in tabs) _destination(tab)],
          ),
        ],
      ),
    );
  }

  static NavigationDestination _destination(_HomeTab tab) {
    final (icon, label) = switch (tab) {
      _HomeTab.workouts => (
        Icons.fitness_center_rounded,
        tr('Treningi', 'Workouts'),
      ),
      _HomeTab.progress => (
        Icons.show_chart_rounded,
        tr('Postępy', 'Progress'),
      ),
      _HomeTab.tools => (Icons.calculate_rounded, tr('Narzędzia', 'Tools')),
      _HomeTab.clients => (Icons.groups_rounded, tr('Podopieczni', 'Clients')),
    };
    return NavigationDestination(icon: Icon(icon), label: label);
  }
}
