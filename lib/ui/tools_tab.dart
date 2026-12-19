import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../domain/progress.dart';
import 'one_rep_max_screen.dart';
import 'theme.dart';
import 'widgets/large_title_bar.dart';

/// Narzędzia poza treningiem. Celowo nie prowadzi do nich ekran treningu,
/// żeby go nie zaśmiecać.
class ToolsTab extends StatelessWidget {
  const ToolsTab({super.key, required this.history});

  /// Źródło ostatnio wpisanej masy ciała.
  final HistoryRepository history;

  Future<double?> _latestBodyWeight() async =>
      TrainingHistory(await history.loadAll()).latestBodyWeightKg;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: const LargeTitleBar(title: 'Narzędzia', canGoBack: false),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 24),
        children: [
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.fromLTRB(18, 10, 12, 10),
              leading: Icon(
                Icons.calculate_rounded,
                size: 30,
                color: theme.colorScheme.primary,
              ),
              title: Text('Kalkulator 1RM', style: theme.textTheme.titleMedium),
              subtitle: const Text(
                'Szacowany maksymalny ciężar z serii i ciężary na inne '
                'liczby powtórzeń',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      OneRepMaxScreen(loadBodyWeight: _latestBodyWeight),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
