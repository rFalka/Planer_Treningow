import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../../domain/list_editing.dart';
import '../../domain/protocol_draft.dart';
import '../widgets/draggable_rows.dart';
import 'intensity_field.dart';
import 'length_field.dart';
import 'value_cell.dart';

/// Odcinki jeden pod drugim, każdy w wierszu z długością i intensywnością.
/// Kolejność zmienia się przez przytrzymanie i przesunięcie.
class SegmentRows extends StatelessWidget {
  const SegmentRows({
    super.key,
    required this.segments,
    required this.name,
    required this.onChanged,
    required this.onRemoved,
    this.hasOptionalIntensity = true,
    this.added,
  });

  final List<SegmentDraft> segments;

  /// Nazwa odcinka dla czytnika ekranu, np. „Rozgrzewka”.
  final String name;
  final ValueChanged<List<SegmentDraft>> onChanged;

  /// Jak [onChanged], ale po usunięciu wiersza.
  final ValueChanged<List<SegmentDraft>> onRemoved;

  /// Czy intensywności wysiłku można nie podać; przerwy zawsze można.
  final bool hasOptionalIntensity;

  /// Dopiero co dodany odcinek, w którym od razu się pisze.
  final Object? added;

  @override
  Widget build(BuildContext context) => DraggableRows(
    items: segments,
    idOf: (segment) => segment.id,
    onChanged: onChanged,
    itemBuilder: _row,
  );

  Widget _row(BuildContext context, int index) {
    final segment = segments[index];
    final label =
        '${segment.isRest ? tr('Przerwa', 'Recovery') : name} ${index + 1}';
    void change(SegmentDraft segment) =>
        onChanged(segments.withReplaced(index, segment));
    final rest = Text(
      tr('przerwa', 'rest'),
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    );
    Widget cells({required bool hasLabel}) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const DragHandle(),
        if (hasLabel)
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 15, 8, 15),
            child: rest,
          ),
        Expanded(
          child: LengthField(
            label: tr('$label: długość', '$label: length'),
            cell: segment.length,
            onChanged: (length) => change(segment.withLength(length)),
            autofocus: segment.id == added,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: IntensityField(
            label: label,
            intensity: segment.intensity,
            onChanged: (intensity) => change(segment.withIntensity(intensity)),
            isOptional: segment.isRest || hasOptionalIntensity,
          ),
        ),
        RemoveButton(
          label: label,
          onPressed: () => onRemoved(segments.without(index)),
        ),
      ],
    );
    if (!segment.isRest) return cells(hasLabel: false);
    return LayoutBuilder(
      builder: (context, constraints) =>
          isNarrowRow(context, constraints.maxWidth)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: DragHandle.width),
                  child: rest,
                ),
                cells(hasLabel: false),
              ],
            )
          : cells(hasLabel: true),
    );
  }
}
