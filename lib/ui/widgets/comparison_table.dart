import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import 'numbers_table.dart';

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
    final hasChanges = rows.any((row) => row.change != null);
    return NumbersTable(
      title: title,
      headers: [
        names.before,
        names.after,
        if (hasChanges) tr('Zmiana', 'Change'),
      ],
      rows: [
        for (final row in rows)
          (
            label: row.label,
            cells: [row.before, row.after, if (hasChanges) row.change ?? '–'],
          ),
      ],
      toneOf: (_, column) => switch (column) {
        0 => NumberTone.quiet,
        1 => NumberTone.plain,
        _ => NumberTone.strong,
      },
      onSelected: onSelected,
    );
  }
}

/// Kiedy różnica w tętnie jeszcze nic nie znaczy.
String get dayToDayNote => tr(
  'Tętno przy tym samym wysiłku zmienia się z dnia na dzień o około 3%, '
      'a spadek po 60 s o około 25%. Mniejsze różnice nic jeszcze nie znaczą.',
  'At the same effort heart rate varies by about 3% from day to day, and the '
      'drop after 60 s by about 25%. Smaller differences do not mean anything '
      'yet.',
);
