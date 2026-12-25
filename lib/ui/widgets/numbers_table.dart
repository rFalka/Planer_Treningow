import 'package:material_ui/material_ui.dart';

/// Wiersz tabeli: podpis i liczby w kolejnych kolumnach.
typedef NumbersRow = ({String label, List<String> cells});

/// Jak bardzo liczba ma się wyróżniać.
enum NumberTone { quiet, plain, strong }

/// Tabela z podpisami po lewej i dwiema albo trzema kolumnami liczb, równo do
/// prawej.
class NumbersTable extends StatelessWidget {
  const NumbersTable({
    super.key,
    required this.headers,
    required this.rows,
    required this.toneOf,
    this.title = '',
    this.selected,
    this.onSelected,
  });

  final List<String> headers;
  final List<NumbersRow> rows;
  final NumberTone Function(int row, int column) toneOf;

  /// Nagłówek kolumny z podpisami.
  final String title;

  /// Numer wyróżnionego wiersza, od zera.
  final int? selected;

  /// Dostaje numer dotkniętego wiersza, od zera.
  final ValueChanged<int>? onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final header = theme.textTheme.labelMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final label = theme.textTheme.bodyMedium;
    final number = theme.textTheme.bodyLarge?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    TextStyle? styleOf(NumberTone tone) => switch (tone) {
      NumberTone.quiet => number?.copyWith(color: colors.onSurfaceVariant),
      NumberTone.plain => number,
      NumberTone.strong => number?.copyWith(fontWeight: FontWeight.w600),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _row(Text(title, style: header), [
          for (final text in headers)
            // Długi nagłówek łamie się na dwa wiersze, bo zmniejszony byłby
            // nieczytelny. Jednego słowa nie ma gdzie złamać.
            if (text.contains(' '))
              Text(text, style: header, textAlign: TextAlign.end)
            else
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerEnd,
                child: Text(text, style: header),
              ),
        ]),
        for (final (index, row) in rows.indexed) ...[
          const Divider(indent: 0),
          _tappable(
            index,
            _row(
              Text(
                row.label,
                style: index == selected
                    ? label?.copyWith(
                        color: colors.tertiary,
                        fontWeight: FontWeight.w600,
                      )
                    : label,
              ),
              [
                for (final (column, text) in row.cells.indexed)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: Text(text, style: styleOf(toneOf(index, column))),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _tappable(int index, Widget row) => switch (onSelected) {
    final onSelected? => Semantics(
      button: true,
      selected: index == selected,
      child: InkWell(
        onTap: () => onSelected(index),
        borderRadius: BorderRadius.circular(8),
        child: row,
      ),
    ),
    null => row,
  };

  static Widget _row(Widget label, List<Widget> cells) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      spacing: 8,
      children: [
        Expanded(flex: 11, child: label),
        for (final cell in cells)
          // Z trzecią kolumną liczby muszą zmieścić się na węższym polu.
          Expanded(flex: cells.length > 2 ? 6 : 8, child: cell),
      ],
    ),
  );
}
