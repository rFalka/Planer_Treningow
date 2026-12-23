import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';

/// Ta sama wielkość z dwóch treningów; [change] to różnica ze znakiem.
typedef ComparedNumber = ({
  String label,
  String before,
  String after,
  String? change,
});

/// Tabela z liczbami z dwóch treningów obok siebie.
class ComparisonTable extends StatelessWidget {
  const ComparisonTable({
    super.key,
    required this.names,
    required this.rows,
    this.title = '',
    this.onSelected,
  });

  /// Jak nazywają się treningi w nagłówku, np. „12 lip” i „23 lip”.
  final ({String before, String after}) names;
  final List<ComparedNumber> rows;

  /// Podpis pierwszej kolumny.
  final String title;

  /// Dostaje numer dotkniętego wiersza, od zera.
  final ValueChanged<int>? onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final labels = theme.textTheme.labelMedium?.copyWith(color: muted);
    final numbers = theme.textTheme.bodyLarge?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final hasChanges = rows.any((row) => row.change != null);
    Widget rowOf(ComparedNumber row, List<TextStyle?> styles) => _Row(
      label: Text(row.label, style: styles.first),
      cells: [row.before, row.after, if (hasChanges) row.change ?? '–'],
      styles: styles.sublist(1),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        rowOf((
          label: title,
          before: names.before,
          after: names.after,
          change: tr('Zmiana', 'Change'),
        ), List.filled(4, labels)),
        for (final (index, row) in rows.indexed) ...[
          const Divider(indent: 0),
          _tappable(
            index,
            rowOf(row, [
              theme.textTheme.bodyMedium,
              numbers?.copyWith(color: muted),
              numbers,
              numbers?.copyWith(fontWeight: FontWeight.w600),
            ]),
          ),
        ],
      ],
    );
  }

  Widget _tappable(int index, Widget row) => switch (onSelected) {
    final onSelected? => Semantics(
      button: true,
      child: InkWell(
        onTap: () => onSelected(index),
        borderRadius: BorderRadius.circular(8),
        child: row,
      ),
    ),
    null => row,
  };
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.cells, required this.styles});

  final Widget label;
  final List<String> cells;
  final List<TextStyle?> styles;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      spacing: 8,
      children: [
        Expanded(flex: 5, child: label),
        for (final (index, text) in cells.indexed)
          Expanded(
            // Z trzecią kolumną liczby muszą zmieścić się na węższym polu.
            flex: cells.length > 2 ? 3 : 4,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: Text(text, style: styles[index]),
            ),
          ),
      ],
    ),
  );
}

/// Kiedy różnica w tętnie jeszcze nic nie znaczy.
String get dayToDayNote => tr(
  'Tętno przy tym samym wysiłku zmienia się z dnia na dzień o około 3%, '
      'a spadek po 60 s o około 25%. Mniejsze różnice nic jeszcze nie znaczą.',
  'At the same effort heart rate varies by about 3% from day to day, and the '
      'drop after 60 s by about 25%. Smaller differences do not mean anything '
      'yet.',
);
