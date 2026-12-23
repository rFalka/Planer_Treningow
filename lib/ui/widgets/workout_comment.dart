import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';

/// Komentarz do treningu. Z [onEdit] dotknięcie otwiera edycję, a bez
/// komentarza widać zachętę; bez [onEdit] pusty nic nie zajmuje.
class WorkoutComment extends StatelessWidget {
  const WorkoutComment(this.comment, {super.key, this.hint, this.onEdit});

  final String comment;

  /// Kto zobaczy komentarz, pod zachętą do jego dodania.
  final String? hint;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    if (comment.isEmpty && onEdit == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final content = Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Icon(
            comment.isEmpty
                ? Icons.add_comment_outlined
                : Icons.mode_comment_outlined,
            size: 20,
            color: comment.isEmpty ? colors.tertiary : colors.onSurfaceVariant,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                if (comment.isEmpty)
                  Text(
                    tr('Dodaj komentarz', 'Add a comment'),
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.tertiary,
                    ),
                  )
                else
                  Text(comment, style: theme.textTheme.bodyLarge),
                if (hint case final hint? when comment.isEmpty)
                  Text(
                    hint,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          if (comment.isNotEmpty && onEdit != null)
            Icon(Icons.edit_outlined, size: 20, color: colors.onSurfaceVariant),
        ],
      ),
    );
    if (onEdit == null) return content;
    return Semantics(
      button: true,
      child: InkWell(onTap: onEdit, child: content),
    );
  }
}
