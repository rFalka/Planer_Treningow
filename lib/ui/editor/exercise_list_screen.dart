import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/exercise_list.dart';
import '../theme.dart';
import '../widgets/grouped_card.dart';
import '../widgets/large_title_bar.dart';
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

  void _read(String text) => setState(() => _list = ExerciseList.parse(text));

  /// Zmienia sam tekst, więc pole i podgląd zawsze mówią to samo.
  void _endBlockBefore(int index) {
    _text.text = _list.endBlockBefore(index);
    _read(_text.text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final exercises = _list.exercises;
    return Scaffold(
      appBar: const LargeTitleBar(title: 'Wklej z PDF'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 4, screenPadding, 24),
        children: [
          TextField(
            controller: _text,
            minLines: 6,
            maxLines: 12,
            keyboardType: TextInputType.multiline,
            inputFormatters: const [CleanTextFormatter()],
            onChanged: _read,
            decoration: const InputDecoration(
              hintText:
                  'Arm Circles 30 seconds\n'
                  'Plank 2 x 20s\n'
                  'Dynamic Stretching\n'
                  'Latissimus Dorsi 10 per side',
              helperText:
                  'Skopiuj tabelę rozgrzewki i wklej ją tutaj w całości.',
              helperMaxLines: 3,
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
          if (exercises.isNotEmpty) ...[
            Text('Odczytane ćwiczenia', style: theme.textTheme.titleLarge),
            const SizedBox(height: 10),
            GroupedCard(
              children: [
                for (final (index, exercise) in exercises.indexed)
                  _preview(theme, index, exercise),
              ],
            ),
            const SizedBox(height: 10),
          ],
          if (exercises.any((exercise) => exercise.group != null))
            Text(
              'Jeśli ćwiczenie nie należy już do bloku, kliknij ikonę '
              'przerwanego łącza. Blok skończy się przed nim.',
              style: theme.textTheme.bodySmall,
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(screenPadding),
        child: FilledButton(
          onPressed: exercises.isEmpty
              ? null
              : () => Navigator.of(context).pop<List<Exercise>>(exercises),
          child: Text('Dodaj ćwiczenia (${exercises.length})'),
        ),
      ),
    );
  }

  Widget _preview(ThemeData theme, int index, Exercise exercise) {
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.only(left: 18, right: 8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(exercise.name, style: theme.textTheme.bodyLarge),
                  if (exercise.group case final group?)
                    Text('Blok: $group', style: muted),
                ],
              ),
            ),
            Text('${exercise.sets} × ${exercise.target}', style: muted),
            if (exercise.group == null)
              const SizedBox(width: 4)
            else
              IconButton(
                onPressed: () => _endBlockBefore(index),
                tooltip: 'Zakończ blok przed: ${exercise.name}',
                icon: const Icon(Icons.link_off_rounded, size: 20),
              ),
          ],
        ),
      ),
    );
  }
}
