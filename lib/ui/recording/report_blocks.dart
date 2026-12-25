import 'package:material_ui/material_ui.dart';

// Części obrazu wspólne dla raportu z treningu i z serii.

/// Liczba z podpisem.
typedef ReportFact = ({String label, String value});

/// Najważniejsze liczby, po trzy w rzędzie albo wszystkie cztery.
class ReportFacts extends StatelessWidget {
  const ReportFacts(this.facts, {super.key});

  final List<ReportFact> facts;

  int get _columns => facts.length == 4 ? 4 : 3;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      spacing: 10,
      children: [
        for (var row = 0; row < facts.length; row += _columns)
          Row(
            spacing: 10,
            children: [
              for (var index = row; index < row + _columns; index++)
                Expanded(
                  child: switch (facts.elementAtOrNull(index)) {
                    (:final label, :final value) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          maxLines: 1,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(value, style: theme.textTheme.titleLarge),
                        ),
                      ],
                    ),
                    null => const SizedBox.shrink(),
                  },
                ),
            ],
          ),
      ],
    );
  }
}

/// Tabela w raporcie: pierwsza kolumna do lewej, a liczby do prawej.
class ReportTable extends StatelessWidget {
  const ReportTable({
    super.key,
    required this.header,
    required this.rows,
    required this.isStrong,
    this.labelFlex = 4,
  });

  final List<String> header;
  final List<List<String>> rows;

  /// Która liczba ma być pogrubiona.
  final bool Function(int row, int column) isStrong;

  /// Szerokość pierwszej kolumny; każda następna ma 3.
  final int labelFlex;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final numbers = theme.textTheme.bodySmall?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _row([
          // Długi nagłówek łamie się na dwa wiersze.
          for (final (column, text) in header.indexed)
            Text(
              text,
              textAlign: column == 0 ? TextAlign.start : TextAlign.end,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ], alignment: CrossAxisAlignment.end),
        for (final (row, cells) in rows.indexed) ...[
          const Divider(indent: 0),
          _row([
            Text(cells.first, style: _styleOf(numbers, row, 0)),
            for (final (index, cell) in cells.skip(1).indexed)
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerEnd,
                child: Text(cell, style: _styleOf(numbers, row, index + 1)),
              ),
          ]),
        ],
      ],
    );
  }

  TextStyle? _styleOf(TextStyle? numbers, int row, int column) =>
      isStrong(row, column)
      ? numbers?.copyWith(fontWeight: FontWeight.w700)
      : numbers;

  Widget _row(
    List<Widget> cells, {
    CrossAxisAlignment alignment = CrossAxisAlignment.center,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3.5),
    child: Row(
      crossAxisAlignment: alignment,
      spacing: 8,
      children: [
        for (final (column, cell) in cells.indexed)
          Expanded(flex: column == 0 ? labelFlex : 3, child: cell),
      ],
    ),
  );
}
