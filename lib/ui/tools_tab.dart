import 'package:material_ui/material_ui.dart';

import '../data/client_repository.dart';
import '../data/history_repository.dart';
import '../data/plan_repository.dart';
import '../domain/language.dart';
import '../domain/progress.dart';
import 'effort_scale_screen.dart';
import 'interval_timer_screen.dart';
import 'one_rep_max_screen.dart';
import 'percent_table_screen.dart';
import 'plate_calculator_screen.dart';
import 'recording/recording_screen.dart';
import 'text_sharing.dart';
import 'theme.dart';
import 'widgets/large_title_bar.dart';
import 'widgets/option_card.dart';

/// Narzędzia poza treningiem. Celowo nie prowadzi do nich ekran treningu,
/// żeby go nie zaśmiecać.
class ToolsTab extends StatelessWidget {
  const ToolsTab({
    super.key,
    required this.history,
    required this.clients,
    required this.plans,
    required this.sharing,
  });

  /// Źródło ostatnio wpisanej masy ciała.
  final HistoryRepository history;

  /// Źródło stref tętna podopiecznych do analizy pliku z zegarka.
  final ClientRepository clients;

  /// Źródło schematów treningu do analizy pliku z zegarka.
  final PlanRepository plans;

  /// Do wysyłania raportu z pliku z zegarka.
  final TextSharing sharing;

  Future<double?> _latestBodyWeight() async =>
      TrainingHistory(await history.loadAll()).latestBodyWeightKg;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: LargeTitleBar(title: tr('Narzędzia', 'Tools'), canGoBack: false),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 24),
        children: [
          _ToolCard(
            icon: Icons.calculate_rounded,
            title: tr('Kalkulator 1RM', '1RM calculator'),
            description: tr(
              'Szacowany maksymalny ciężar z serii i ciężary na inne '
                  'liczby powtórzeń',
              'Estimated maximum weight from one set, and weights for '
                  'other rep counts',
            ),
            open: (_) => OneRepMaxScreen(loadBodyWeight: _latestBodyWeight),
          ),
          const SizedBox(height: OptionCard.gap),
          _ToolCard(
            icon: Icons.percent_rounded,
            title: tr('Tabela % 1RM', '% 1RM table'),
            description: tr(
              'Ile powtórzeń z danym procentem i jaki ciężar na 5 powtórzeń '
                  'z RIR 2',
              'How many reps at a percentage, and what weight for 5 reps at '
                  'RIR 2',
            ),
            open: (_) => const PercentTableScreen(),
          ),
          const SizedBox(height: OptionCard.gap),
          _ToolCard(
            icon: Icons.swap_horiz_rounded,
            title: tr('RIR i RPE', 'RIR and RPE'),
            description: tr(
              'Przelicza zapis z planu, np. RPE 7-8-9 na RIR 3-2-1',
              'Converts plan notation, e.g. RPE 7-8-9 to RIR 3-2-1',
            ),
            open: (_) => EffortScaleScreen(sharing: sharing),
          ),
          const SizedBox(height: OptionCard.gap),
          _ToolCard(
            icon: Icons.fitness_center_rounded,
            title: tr('Kalkulator talerzy', 'Plate calculator'),
            description: tr(
              'Jakie talerze założyć na sztangę na zadany ciężar',
              'Which plates to load for a given weight',
            ),
            open: (_) => const PlateCalculatorScreen(),
          ),
          const SizedBox(height: OptionCard.gap),
          _ToolCard(
            icon: Icons.timer_outlined,
            title: tr('Minutnik interwałów', 'Interval timer'),
            description: tr(
              'Praca, przerwa i rundy z sygnałami, bez planu i bez zapisu',
              'Work, rest and rounds with signals, without a plan or a record',
            ),
            open: (_) => const IntervalTimerScreen(),
          ),
          const SizedBox(height: OptionCard.gap),
          _ToolCard(
            icon: Icons.monitor_heart_outlined,
            title: tr('Analiza pliku .fit', '.fit file analysis'),
            description: tr(
              'Tętno, tempo, moc i interwały z pliku z zegarka, bez '
                  'zapisywania',
              'Heart rate, pace, power and intervals from a watch file, '
                  'without saving it',
            ),
            open: (_) => RecordingScreen(
              clients: clients,
              plans: plans,
              sharing: sharing,
            ),
          ),
        ],
      ),
    );
  }
}

/// Wejście do jednego narzędzia.
class _ToolCard extends StatelessWidget {
  const _ToolCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.open,
  });

  final IconData icon;
  final String title;
  final String description;
  final WidgetBuilder open;

  @override
  Widget build(BuildContext context) => OptionCard(
    icon: icon,
    title: title,
    description: description,
    isSpacious: true,
    onTap: () =>
        Navigator.of(context).push(MaterialPageRoute<void>(builder: open)),
  );
}
