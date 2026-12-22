import 'package:material_ui/material_ui.dart';

import '../../domain/completed_workout.dart';
import '../../domain/errors.dart';
import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../theme.dart';
import 'number_field.dart';

/// Pyta o masę ciała, np. przed treningiem z podciąganiem.
///
/// Zwraca wpisaną masę. `null` oznacza zamknięcie okna bez zmiany albo,
/// gdy [isRequired], przycisk „Wróć”. Wymagane okno nie zamyka się
/// przeciągnięciem ani dotknięciem obok.
Future<double?> showBodyWeightSheet(
  BuildContext context, {
  required String action,
  double? initial,
  bool isRequired = false,
}) => showModalBottomSheet<double>(
  context: context,
  isScrollControlled: true,
  showDragHandle: !isRequired,
  isDismissible: !isRequired,
  enableDrag: !isRequired,
  builder: (_) => _BodyWeightSheet(
    action: action,
    initial: initial,
    isRequired: isRequired,
  ),
);

class _BodyWeightSheet extends StatefulWidget {
  const _BodyWeightSheet({
    required this.action,
    required this.initial,
    required this.isRequired,
  });

  final String action;
  final double? initial;
  final bool isRequired;

  @override
  State<_BodyWeightSheet> createState() => _BodyWeightSheetState();
}

class _BodyWeightSheetState extends State<_BodyWeightSheet> {
  late final _weight = TextEditingController(
    text: switch (widget.initial) {
      final weight? => formatWeight(weight),
      null => '',
    },
  )..addListener(() => setState(() {}));

  @override
  void dispose() {
    _weight.dispose();
    super.dispose();
  }

  /// Poprawna masa albo `null` z komunikatem w [_error].
  double? get _value {
    final weight = parseNumber(_weight.text);
    if (weight == null) return null;
    try {
      return checkBodyWeight(weight);
    } on ValidationException {
      return null;
    }
  }

  String? get _error => _weight.text.trim().isEmpty || _value != null
      ? null
      : tr(
          'Masa ciała: podaj od 20 do 400 kg.',
          'Body weight: enter 20 to 400 kg.',
        );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final value = _value;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        screenPadding,
        widget.isRequired ? 24 : 0,
        screenPadding,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text(
              tr('Masa ciała', 'Body weight'),
              style: theme.textTheme.headlineSmall,
            ),
            Text(
              tr(
                'W tym treningu są ćwiczenia z masą ciała. Szacowany 1RM '
                    'i wykresy liczą się z masy ciała i obciążenia.',
                'This workout has body-weight exercises. Estimated 1RM and '
                    'charts use body weight plus added weight.',
              ),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            NumberField.large(
              label: tr('Masa ciała (kg)', 'Body weight (kg)'),
              controller: _weight,
              step: 0.5,
              startValue: widget.initial ?? 70,
              decimal: true,
            ),
            if (_error case final error?)
              Text(error, style: TextStyle(color: theme.colorScheme.error)),
            FilledButton(
              onPressed: value == null
                  ? null
                  : () => Navigator.of(context).pop(value),
              style: FilledButton.styleFrom(minimumSize: const Size(64, 56)),
              child: Text(widget.action),
            ),
            if (widget.isRequired)
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(tr('Wróć', 'Back')),
              ),
          ],
        ),
      ),
    );
  }
}
