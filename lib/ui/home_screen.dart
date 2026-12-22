import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../data/plan_repository.dart';
import '../domain/errors.dart';
import '../domain/language.dart';
import 'file_exchange.dart';
import 'text_sharing.dart';
import 'formatting.dart';
import 'progress_tab.dart';
import 'tools_tab.dart';
import 'session_screen.dart';
import 'summary_screen.dart';
import 'widgets/leave_workout_sheet.dart';
import 'workouts_tab.dart';

/// Ekran główny z zakładkami: treningi i historia.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.plans,
    required this.samples,
    required this.history,
    required this.files,
    required this.sharing,
  });

  final EditablePlanRepository plans;
  final PlanRepository samples;
  final HistoryRepository history;
  final FileExchange files;
  final TextSharing sharing;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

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
      details: tr(
        '${session.workout.name} · ${formatDateTime(session.startedAt)}\n'
            'Zapisane serie: ${session.completedSets} '
            'z ${session.workout.workingSets}.',
        '${session.workout.name} · '
            '${formatDateTime(session.startedAt)}\nSaved sets: '
            '${session.completedSets} of '
            '${session.workout.workingSets}.',
      ),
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
        final completed = session.finish(saved.savedAt);
        await navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => SummaryScreen(
              workout: completed,
              history: history,
              assistantEnabled: session.assistantEnabled,
              fromTrainer: session.fromTrainer,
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
    return Scaffold(
      // Zakładka powstaje przy każdym przełączeniu, więc historia zawsze
      // zawiera ostatnio zapisany trening.
      body: switch (_tab) {
        0 => WorkoutsTab(
          plans: widget.plans,
          samples: widget.samples,
          history: widget.history,
          files: widget.files,
          sharing: widget.sharing,
        ),
        1 => ProgressTab(history: widget.history, plans: widget.plans),
        _ => ToolsTab(history: widget.history),
      },
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Divider(indent: 0),
          NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (tab) => setState(() => _tab = tab),
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.fitness_center_rounded),
                label: tr('Treningi', 'Workouts'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.show_chart_rounded),
                label: tr('Postępy', 'Progress'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.calculate_rounded),
                label: tr('Narzędzia', 'Tools'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
