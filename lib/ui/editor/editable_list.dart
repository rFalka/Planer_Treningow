import 'package:material_ui/material_ui.dart';

import '../../domain/list_editing.dart';

/// Opis jednego wiersza [EditableList].
typedef EditableRow = ({String? label, String title, String subtitle});

/// Pozycja w menu wiersza lub bloku.
typedef EditableAction = ({String label, VoidCallback onSelected});

/// Wspólna ramka kilku sąsiednich wierszy, np. superserii.
class EditableBlock {
  const EditableBlock({
    required this.title,
    required this.actions,
    required this.isFirst,
    required this.isLast,
    this.hint,
  });

  final String title;
  final List<EditableAction> actions;

  /// Położenie wiersza w bloku: pierwszy ma nagłówek, ostatni zamyka ramkę.
  final bool isFirst;
  final bool isLast;
  final String? hint;
}

/// Lista, w której elementy można otwierać, przestawiać, powielać i usuwać.
///
/// Wspólna dla treningów w planie i ćwiczeń w treningu. Nie zmienia
/// otrzymanej listy, tylko przekazuje nową przez [onChanged].
class EditableList<T> extends StatelessWidget {
  const EditableList({
    super.key,
    required this.items,
    required this.describe,
    required this.duplicate,
    required this.onOpen,
    required this.onChanged,
    required this.onRemoved,
    required this.emptyMessage,
    required this.footer,
    this.move,
    this.blockAt,
    this.actionsAt,
  });

  final List<T> items;
  final EditableRow Function(T item) describe;

  /// Tworzy element, który trafi na listę po wybraniu „Powiel”.
  final T Function(T item) duplicate;
  final void Function(int index) onOpen;
  final void Function(List<T> items) onChanged;

  /// Jak [onChanged], ale po usunięciu elementu o podanej nazwie.
  final void Function(List<T> items, String title) onRemoved;

  final String emptyMessage;

  /// Przyciski dodawania, zawsze pod ostatnim elementem.
  final Widget footer;

  /// Przeniesienie elementu, gdy zwykła zmiana kolejności nie wystarcza.
  final List<T> Function(int from, int to)? move;

  /// Blok, w którym stoi wiersz; `null` dla wiersza poza blokiem.
  final EditableBlock? Function(int index)? blockAt;

  /// Dodatkowe pozycje w menu wiersza.
  final List<EditableAction> Function(int index)? actionsAt;

  @override
  Widget build(BuildContext context) {
    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      buildDefaultDragHandles: false,
      itemCount: items.length,
      onReorderItem: (from, to) =>
          onChanged(move?.call(from, to) ?? items.withMoved(from, to)),
      itemBuilder: (context, index) => KeyedSubtree(
        // Ten sam element może wystąpić dwa razy, więc klucz ma też numer.
        key: ValueKey((index, identityHashCode(items[index]))),
        child: switch (blockAt?.call(index)) {
          final block? => _blockRow(context, index, block),
          null => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _row(context, index),
          ),
        },
      ),
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(emptyMessage, textAlign: TextAlign.center),
            ),
          footer,
        ],
      ),
    );
  }

  /// Wiersz wewnątrz wspólnej ramki bloku.
  Widget _blockRow(BuildContext context, int index, EditableBlock block) {
    final theme = Theme.of(context);
    const radius = Radius.circular(12);
    return Container(
      margin: EdgeInsets.only(bottom: block.isLast ? 8 : 0),
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.vertical(
          top: block.isFirst ? radius : Radius.zero,
          bottom: block.isLast ? radius : Radius.zero,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (block.isFirst)
            Row(
              children: [
                const SizedBox(width: 8),
                Expanded(
                  child: Text(block.title, style: theme.textTheme.titleSmall),
                ),
                _menu('Blok: ${block.title}', block.actions),
              ],
            ),
          _row(context, index, color: theme.colorScheme.surface),
          if (block.isLast && block.hint != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
              child: Text(block.hint!, style: theme.textTheme.bodySmall),
            ),
        ],
      ),
    );
  }

  Widget _menu(String tooltip, List<EditableAction> actions) =>
      PopupMenuButton<VoidCallback>(
        tooltip: tooltip,
        onSelected: (action) => action(),
        itemBuilder: (_) => [
          for (final action in actions)
            PopupMenuItem(value: action.onSelected, child: Text(action.label)),
        ],
      );

  Widget _row(BuildContext context, int index, {Color? color}) {
    final theme = Theme.of(context);
    final item = items[index];
    final row = describe(item);
    return Card(
      color: color,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onOpen(index),
        child: Row(
          children: [
            ReorderableDragStartListener(
              index: index,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 20),
                child: Icon(Icons.drag_indicator, semanticLabel: 'Przestaw'),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (row.label case final label?)
                      Text(
                        label,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.secondary,
                        ),
                      ),
                    Text(row.title, style: theme.textTheme.titleSmall),
                    Text(
                      row.subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _menu('Więcej: ${row.title}', [
              (
                label: 'Powiel',
                onSelected: () =>
                    onChanged(items.withInserted(index + 1, duplicate(item))),
              ),
              ...?actionsAt?.call(index),
              (
                label: 'Usuń',
                onSelected: () => onRemoved(items.without(index), row.title),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
