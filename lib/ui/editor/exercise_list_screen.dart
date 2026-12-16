import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/exercise_list.dart';
import 'clean_text_formatter.dart';

/// Wklejanie całej tabeli ćwiczeń, np. rozgrzewki z planu PDF. Zwraca
/// odczytane ćwiczenia.
class ExerciseListScreen extends StatefulWidget {
  const ExerciseListScreen({super.key});

  @override
  State<ExerciseListScreen> createState() => _ExerciseListScreenState();
}

class _ExerciseListScreenState extends State<ExerciseListScreen> {
  final _text = TextEditingController();
  var _list = ExerciseList.parse('');

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final exercises = _list.exercises;
    return Scaffold(
      appBar: AppBar(title: const Text('Wklej listę ćwiczeń')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _text,
            minLines: 6,
            maxLines: 12,
            keyboardType: TextInputType.multiline,
            inputFormatters: const [CleanTextFormatter()],
            onChanged: (text) =>
                setState(() => _list = ExerciseList.parse(text)),
            decoration: const InputDecoration(
              hintText:
                  'Arm Circles 30 seconds\n'
                  'Plank 2 x 20s\n'
                  'Banded Shoulder Rotation:\n'
                  'External 10 per side',
              helperText:
                  'Jedno ćwiczenie w wierszu, tak jak w tabeli rozgrzewki. '
                  'Wiersz z dwukropkiem na końcu nazywa blok aż do pustego '
                  'wiersza.',
              helperMaxLines: 4,
            ),
          ),
          const SizedBox(height: 16),
          if (_list.skippedLines.isNotEmpty) ...[
            Text(
              'Pominięte wiersze (bez powtórzeń ani czasu)',
              style: theme.textTheme.titleSmall,
            ),
            for (final line in _list.skippedLines)
              Text(
                line,
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
              ),
            const SizedBox(height: 16),
          ],
          if (exercises.isNotEmpty)
            Text('Odczytane ćwiczenia', style: theme.textTheme.titleSmall),
          for (final exercise in exercises)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(exercise.name),
              subtitle: exercise.group == null ? null : Text(exercise.group!),
              trailing: Text('${exercise.sets} × ${exercise.target}'),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(12),
        child: FilledButton(
          onPressed: exercises.isEmpty
              ? null
              : () => Navigator.of(context).pop<List<Exercise>>(exercises),
          child: Text('Dodaj ćwiczenia (${exercises.length})'),
        ),
      ),
    );
  }
}
