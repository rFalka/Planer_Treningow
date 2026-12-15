import 'package:material_ui/material_ui.dart';

import '../../domain/list_editing.dart';

/// Opis jednego wiersza [EditableList].
typedef EditableRow = ({String? label, String title, String subtitle});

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

  @override
  Widget build(BuildContext context) {
    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      buildDefaultDragHandles: false,
      itemCount: items.length,
      onReorderItem: (from, to) => onChanged(items.withMoved(from, to)),
      itemBuilder: (context, index) => Padding(
        // Ten sam element może wystąpić dwa razy, więc klucz ma też numer.
        key: ValueKey((index, identityHashCode(items[index]))),
        padding: const EdgeInsets.only(bottom: 8),
        child: _row(context, index),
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

  Widget _row(BuildContext context, int index) {
    final theme = Theme.of(context);
    final item = items[index];
    final row = describe(item);
    return Card(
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
            PopupMenuButton<VoidCallback>(
              tooltip: 'Więcej: ${row.title}',
              onSelected: (action) => action(),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: () =>
                      onChanged(items.withInserted(index + 1, duplicate(item))),
                  child: const Text('Powiel'),
                ),
                PopupMenuItem(
                  value: () => onRemoved(items.without(index), row.title),
                  child: const Text('Usuń'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
