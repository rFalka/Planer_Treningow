import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../../domain/list_editing.dart';
import '../theme.dart';

/// Opis jednego wiersza [EditableList].
typedef EditableRow = ({String? label, String title, String subtitle});

/// Pozycja w menu wiersza lub bloku.
typedef EditableAction = ({String label, VoidCallback onSelected});

/// Wspólna ramka kilku sąsiednich wierszy, np. superserii.
class EditableBlock {
  const EditableBlock({
    required this.title,
    required this.color,
    required this.actions,
    required this.isFirst,
    required this.isLast,
    this.hint,
  });

  final String title;
  final Color color;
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
    this.header,
    this.footer,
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

  /// Przycisk nad pierwszym elementem, np. do usunięcia wszystkich.
  final Widget? header;

  /// Dodatkowy przycisk pod ostatnim elementem.
  final Widget? footer;

  /// Przeniesienie elementu, gdy zwykła zmiana kolejności nie wystarcza.
  final List<T> Function(int from, int to)? move;

  /// Blok, w którym stoi wiersz; `null` dla wiersza poza blokiem.
  final EditableBlock? Function(int index)? blockAt;

  /// Dodatkowe pozycje w menu wiersza.
  final List<EditableAction> Function(int index)? actionsAt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(screenPadding, 12, screenPadding, 24),
      buildDefaultDragHandles: false,
      // Przenoszony wiersz unosi się nad listą.
      proxyDecorator: (child, _, _) => Material(
        color: theme.colorScheme.surfaceContainer,
        elevation: 8,
        borderRadius: BorderRadius.circular(cardRadius),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
      itemCount: items.length,
      onReorderItem: (from, to) =>
          onChanged(move?.call(from, to) ?? items.withMoved(from, to)),
      itemBuilder: (context, index) => KeyedSubtree(
        // Ten sam element może wystąpić dwa razy, więc klucz ma też numer.
        key: ValueKey((index, identityHashCode(items[index]))),
        child: _item(theme, index),
      ),
      header: header,
      footer: Column(
        children: [
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 48, 16, 24),
              child: Text(
                emptyMessage,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ?footer,
        ],
      ),
    );
  }

  /// Samodzielny wiersz jest osobną kartą, a wiersze bloku tworzą wspólną:
  /// pierwszy ma nagłówek i górne rogi, ostatni dolne.
  Widget _item(ThemeData theme, int index) {
    final block = blockAt?.call(index);
    final isFirst = block?.isFirst ?? true;
    final isLast = block?.isLast ?? true;
    const radius = Radius.circular(cardRadius);
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 10 : 0),
      child: Material(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.vertical(
          top: isFirst ? radius : Radius.zero,
          bottom: isLast ? radius : Radius.zero,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (block != null && isFirst) _blockHeader(theme, block),
            _row(theme, index),
            if (!isLast) const Divider(),
            if (isLast && block?.hint != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
                child: Text(
                  block!.hint!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _blockHeader(ThemeData theme, EditableBlock block) => Padding(
    padding: const EdgeInsets.only(left: 18, right: 4, top: 4),
    child: Row(
      spacing: 8,
      children: [
        Icon(Icons.link_rounded, size: 20, color: block.color),
        Expanded(
          child: Text(
            block.title,
            style: theme.textTheme.titleSmall?.copyWith(color: block.color),
          ),
        ),
        _menu(
          tr('Blok: ${block.title}', 'Block: ${block.title}'),
          block.actions,
        ),
      ],
    ),
  );

  Widget _menu(String tooltip, List<EditableAction> actions) =>
      PopupMenuButton<VoidCallback>(
        tooltip: tooltip,
        icon: const Icon(Icons.more_horiz_rounded),
        onSelected: (action) => action(),
        itemBuilder: (_) => [
          for (final action in actions)
            PopupMenuItem(value: action.onSelected, child: Text(action.label)),
        ],
      );

  Widget _row(ThemeData theme, int index) {
    final item = items[index];
    final row = describe(item);
    final muted = theme.colorScheme.onSurfaceVariant;
    return InkWell(
      onTap: () => onOpen(index),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 4, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  if (row.label case final label?)
                    Text(
                      label,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.tertiary,
                      ),
                    ),
                  Text(row.title, style: theme.textTheme.titleMedium),
                  Text(
                    row.subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
                ],
              ),
            ),
          ),
          _menu(tr('Więcej: ${row.title}', 'More: ${row.title}'), [
            (
              label: tr('Powiel', 'Duplicate'),
              onSelected: () =>
                  onChanged(items.withInserted(index + 1, duplicate(item))),
            ),
            ...?actionsAt?.call(index),
            (
              label: tr('Usuń', 'Delete'),
              onSelected: () => onRemoved(items.without(index), row.title),
            ),
          ]),
          ReorderableDragStartListener(
            index: index,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 18, 16, 18),
              child: Icon(
                Icons.drag_handle_rounded,
                semanticLabel: tr('Przestaw', 'Reorder'),
                color: muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
