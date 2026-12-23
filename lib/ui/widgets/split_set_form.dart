import 'package:material_ui/material_ui.dart';

import '../../domain/errors.dart';
import '../../domain/exercise.dart';
import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../../domain/set_result.dart';
import '../../domain/split_set_result.dart';
import '../../domain/technique/technique.dart';
import 'number_field.dart';
import 'parts_editor.dart';
import 'set_editor.dart';

/// Formularz serii zapisywanej w częściach, np. klastra albo drop setu.
///
/// Liczby są od razu takie jak w planie, więc poprawia się tylko to, co
/// wyszło inaczej. Wygląd pól zależy od techniki.
abstract class SplitSetForm extends StatefulWidget {
  const SplitSetForm._({
    super.key,
    required this.exercise,
    required this.setIndex,
    required this.onSave,
    this.side,
    this.suggestedWeight,
    this.suggestedParts,
    this.bodyWeightKg = 0,
  });

  factory SplitSetForm.of(
    SpecialExercise exercise, {
    Key? key,
    required int setIndex,
    required void Function(SetResult result) onSave,
    Side? side,
    double? suggestedWeight,
    List<SetPart>? suggestedParts,
    double bodyWeightKg = 0,
  }) => switch (exercise.technique) {
    DropSet() => _DropSetForm(
      key: key,
      exercise: exercise,
      setIndex: setIndex,
      onSave: onSave,
      side: side,
      suggestedWeight: suggestedWeight,
      suggestedParts: suggestedParts,
      bodyWeightKg: bodyWeightKg,
    ),
    Emom() => _RoundsForm(
      key: key,
      exercise: exercise,
      setIndex: setIndex,
      onSave: onSave,
      side: side,
      suggestedWeight: suggestedWeight,
      suggestedParts: suggestedParts,
    ),
    _ => _PartsForm(
      key: key,
      exercise: exercise,
      setIndex: setIndex,
      onSave: onSave,
      side: side,
      suggestedWeight: suggestedWeight,
      suggestedParts: suggestedParts,
    ),
  };

  final SpecialExercise exercise;
  final int setIndex;
  final Side? side;

  /// Ciężar wpisany na start.
  final double? suggestedWeight;

  /// Części wpisane na start, np. z pierwszej strony; `null` oznacza cel
  /// z planu.
  final List<SetPart>? suggestedParts;

  /// Dzisiejsza masa ciała w ćwiczeniu, w którym podnosi się własne ciało.
  final double bodyWeightKg;

  /// Zapisuje wynik. Może zgłosić błąd, który formularz pokaże.
  final void Function(SetResult result) onSave;
}

abstract class _SplitSetState<T extends SplitSetForm>
    extends SetEditorState<T> {
  @override
  SpecialExercise get exercise => widget.exercise;

  @override
  int get setIndex => widget.setIndex;

  @override
  void Function(SetResult result) get onSave => widget.onSave;

  Technique get technique => exercise.technique;

  /// Powtórzenia albo sekundy kolejnych części na start.
  List<int> get startValues => switch (widget.suggestedParts) {
    final parts? => [
      for (final (index, planned) in technique.plannedParts.indexed)
        index < parts.length ? parts[index].value : planned,
    ],
    null => [...technique.plannedParts],
  };

  @override
  void initState() {
    super.initState();
    if (widget.suggestedWeight case final kg?) weight.text = formatWeight(kg);
  }

  /// Wynik z tym samym ciężarem w każdej części.
  SetResult evenResult(List<int> values) => SplitSetResult.even(
    measure: exercise.measure,
    values: values,
    weightKg: exercise.tracksWeight ? readWeight() : null,
    reserve: readReserve(),
    side: widget.side,
  );
}

/// Klaster, rest-pause i powtórzenia na czas: części obok siebie.
class _PartsForm extends SplitSetForm {
  const _PartsForm({
    super.key,
    required super.exercise,
    required super.setIndex,
    required super.onSave,
    super.side,
    super.suggestedWeight,
    super.suggestedParts,
  }) : super._();

  @override
  State<_PartsForm> createState() => _PartsFormState();
}

class _PartsFormState extends _SplitSetState<_PartsForm> {
  late final _values = startValues;

  /// Pominięte części mają zero, a te, do których ktoś wrócił, znowu wartość
  /// na start.
  @override
  void keepParts(int done) {
    if (done == 0) return;
    setState(() {
      for (final (index, start) in startValues.indexed) {
        if (index >= done) {
          _values[index] = 0;
        } else if (_values[index] == 0) {
          _values[index] = start;
        }
      }
    });
  }

  @override
  SetResult readResult() => evenResult(_values);

  @override
  Widget build(BuildContext context) => column([
    PartsEditor(
      label: switch (exercise.measure) {
        Measure.seconds => tr(
          'Sekundy w kolejnych powtórzeniach',
          'Seconds in each rep',
        ),
        _ => tr('Powtórzenia w kolejnych częściach', 'Reps in each part'),
      },
      values: _values,
      nameOf: technique.partName,
      onChanged: (index, value) => setState(() => _values[index] = value),
    ),
    if (exercise.tracksWeight) weightField(),
    if (targetReserve case final target?) reserveField(target),
  ]);
}

/// EMOM: ile rund się udało i po ile powtórzeń.
class _RoundsForm extends SplitSetForm {
  const _RoundsForm({
    super.key,
    required super.exercise,
    required super.setIndex,
    required super.onSave,
    super.side,
    super.suggestedWeight,
    super.suggestedParts,
  }) : super._();

  @override
  State<_RoundsForm> createState() => _RoundsFormState();
}

class _RoundsFormState extends _SplitSetState<_RoundsForm> {
  late final _rounds = TextEditingController(
    text: '${widget.suggestedParts?.length ?? technique.plannedParts.length}',
  );
  late final _reps = TextEditingController(text: '${startValues.first}');

  static String get _roundsLabel => tr('Zrobione rundy', 'Rounds done');
  static String get _repsLabel => tr('Powtórzenia w rundzie', 'Reps per round');

  @override
  void dispose() {
    _rounds.dispose();
    _reps.dispose();
    super.dispose();
  }

  @override
  void keepParts(int done) {
    if (done > 0) _rounds.text = '$done';
  }

  @override
  SetResult readResult() {
    final rounds = read(_rounds, _roundsLabel).toInt();
    final most = technique.plannedParts.length;
    if (rounds < 1 || rounds > most) {
      throw ValidationException(
        tr(
          '$_roundsLabel: podaj od 1 do $most.',
          '$_roundsLabel: enter 1 to $most.',
        ),
      );
    }
    return evenResult(List.filled(rounds, read(_reps, _repsLabel).toInt()));
  }

  @override
  Widget build(BuildContext context) => column([
    NumberField.large(label: _roundsLabel, controller: _rounds, startValue: 1),
    NumberField.large(label: _repsLabel, controller: _reps, startValue: 1),
    if (exercise.tracksWeight) weightField(),
    if (targetReserve case final target?) reserveField(target),
  ]);
}

/// Drop set: tabela ciężarów i powtórzeń. Ciężary zrzutów liczą się
/// z pierwszego, dopóki ktoś nie wpisze własnych.
class _DropSetForm extends SplitSetForm {
  const _DropSetForm({
    super.key,
    required super.exercise,
    required super.setIndex,
    required super.onSave,
    super.side,
    super.suggestedWeight,
    super.suggestedParts,
    super.bodyWeightKg,
  }) : super._();

  @override
  State<_DropSetForm> createState() => _DropSetFormState();
}

class _DropSetFormState extends _SplitSetState<_DropSetForm> {
  DropSet get _dropSet => technique as DropSet;

  late final _reps = [
    for (final value in startValues) TextEditingController(text: '$value'),
  ];

  /// Ciężary zrzutów; pierwszy ciężar jest w [weight].
  late final _drops = [
    for (var drop = 0; drop < _dropSet.drops; drop++) TextEditingController(),
  ];

  /// Ostatnio wyliczone teksty. Inny tekst w polu wpisał użytkownik.
  late final _computed = List.filled(_dropSet.drops, '');

  @override
  void initState() {
    super.initState();
    _computeDrops();
    if (widget.suggestedParts case final parts?) {
      for (final (index, drop) in _drops.indexed) {
        if (parts.elementAtOrNull(index + 1)?.weightKg case final kg?) {
          drop.text = formatWeight(kg);
        }
      }
    }
    weight.addListener(_computeDrops);
  }

  @override
  void dispose() {
    for (final controller in [..._reps, ..._drops]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _computeDrops() {
    final first = parseNumber(weight.text);
    final weights = first == null
        ? null
        : _dropSet.weightsFrom(
            first,
            stepKg: exercise.weightStepKg,
            bodyKg: exercise.usesBodyweight ? widget.bodyWeightKg : 0,
          );
    for (final (index, drop) in _drops.indexed) {
      final text = weights == null ? '' : formatWeight(weights[index + 1]);
      if (drop.text == _computed[index]) drop.text = text;
      _computed[index] = text;
    }
  }

  @override
  SetResult readResult() {
    final weights = [
      if (exercise.tracksWeight) ...[
        readWeight(),
        for (final (index, drop) in _drops.indexed)
          drop.text.trim().isEmpty
              ? null
              : read(drop, technique.partName(index + 1)),
      ],
    ];
    final reps = [
      for (final (index, field) in _reps.indexed)
        field.text.trim().isEmpty
            ? 0
            : read(field, technique.partName(index)).toInt(),
    ];
    // Zrzuty, których już nie było, nie trafiają do wyniku.
    final done = reps.lastIndexWhere((count) => count > 0) + 1;
    return SplitSetResult(
      measure: exercise.measure,
      reserve: readReserve(),
      side: widget.side,
      parts: [
        for (final (index, count) in reps.take(done > 0 ? done : 1).indexed)
          (value: count, weightKg: weights.elementAtOrNull(index)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => column([
    Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 14, 14),
        child: Column(
          spacing: 8,
          children: [
            _row(
              context,
              '',
              weight: exercise.usesBodyweight
                  ? tr('Obciążenie (kg)', 'Added (kg)')
                  : tr('Ciężar (kg)', 'Weight (kg)'),
              reps: tr('Powtórzenia', 'Reps'),
            ),
            for (final (index, reps) in _reps.indexed)
              _row(
                context,
                technique.partName(index),
                weightField: index == 0 ? weight : _drops[index - 1],
                repsField: reps,
              ),
          ],
        ),
      ),
    ),
    if (targetReserve case final target?) reserveField(target),
  ]);

  /// Wiersz tabeli: nagłówek z podpisami kolumn albo część serii z polami.
  Widget _row(
    BuildContext context,
    String name, {
    String? weight,
    String? reps,
    TextEditingController? weightField,
    TextEditingController? repsField,
  }) {
    final theme = Theme.of(context);
    Widget cell(
      String? header,
      TextEditingController? field, {
      required String label,
      bool decimal = false,
    }) => Expanded(
      flex: 4,
      child: field == null
          ? Text(
              header ?? '',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          : NumberInput(
              label: '$name: $label',
              controller: field,
              decimal: decimal,
              hint: '–',
            ),
    );
    return Row(
      spacing: 10,
      children: [
        Expanded(flex: 5, child: Text(name, style: theme.textTheme.bodyLarge)),
        if (exercise.tracksWeight)
          cell(
            weight,
            weightField,
            label: tr('ciężar', 'weight'),
            decimal: true,
          ),
        cell(reps, repsField, label: tr('powtórzenia', 'reps')),
      ],
    );
  }
}
