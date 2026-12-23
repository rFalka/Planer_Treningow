import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/endurance_equipment.dart';
import '../../domain/endurance_result.dart';
import '../../domain/errors.dart';
import '../../domain/exercise.dart';
import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../../domain/protocol_run.dart';
import '../../domain/stair_machine.dart';
import 'choice_box.dart';
import 'number_field.dart';

/// Wynik protokołu: jedna prędkość, moc albo poziom na cały trening i RPE.
/// Wszystko można zostawić puste, bo czas odcinków jest już zapisany.
class EnduranceResultForm extends StatefulWidget {
  const EnduranceResultForm({
    super.key,
    required this.exercise,
    required this.run,
    required this.onSave,
    this.initial,
    this.previous,
    this.machine,
  });

  final EnduranceExercise exercise;

  /// Schody z ustawień; zapisują się z wynikiem.
  final StairMachine? machine;

  /// Zakończony przebieg, z którego biorą się odcinki.
  final ProtocolRun run;
  final ValueChanged<EnduranceResult> onSave;

  /// Cofnięty wynik do poprawienia.
  final EnduranceResult? initial;

  /// Wynik z poprzedniego razu na tym samym sprzęcie. Widać go szarym drukiem
  /// w pustym polu, a sam się nie zapisze.
  final EnduranceResult? previous;

  @override
  State<EnduranceResultForm> createState() => EnduranceResultFormState();
}

class EnduranceResultFormState extends State<EnduranceResultForm> {
  late final _output = TextEditingController(
    text: switch ((_metric, widget.initial?.output)) {
      (final metric?, final output?) when widget.initial?.metric == metric =>
        metric.formatPlain(output),
      _ => '',
    },
  );
  late final _incline = TextEditingController(
    text: switch (widget.initial?.incline ?? widget.exercise.incline) {
      final incline? => formatNumber(incline),
      null => '',
    },
  );
  late final _steps = TextEditingController(
    text: '${widget.initial?.stepsPerMinute ?? ''}',
  );
  late int? _effort = widget.initial?.effort;
  String? _error;

  EnduranceMetric? get _metric => widget.exercise.equipment.metric;

  double? get _previousOutput => widget.previous?.output;

  @override
  void dispose() {
    _output.dispose();
    _incline.dispose();
    _steps.dispose();
    super.dispose();
  }

  void save() {
    try {
      final output = _output.text.trim().isEmpty
          ? null
          : _metric!.parse(_output.text);
      widget.onSave(
        EnduranceResult(
          startedAt: widget.run.startedAt,
          laps: widget.run.laps,
          metric: output == null ? null : _metric,
          output: output,
          incline: widget.exercise.equipment.hasIncline
              ? parseNumber(_incline.text)
              : null,
          stepsPerMinute: int.tryParse(_steps.text.trim()),
          machine: widget.exercise.equipment == EnduranceEquipment.stairs
              ? widget.machine
              : null,
          effort: _effort,
        ),
      );
    } on AppException catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final equipment = widget.exercise.equipment;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        if (_metric case final metric?)
          metric == EnduranceMetric.split
              ? _splitField(theme, metric)
              : NumberField.large(
                  label: metric.label,
                  controller: _output,
                  step: switch (metric) {
                    EnduranceMetric.speed => 0.5,
                    EnduranceMetric.power => 5,
                    _ => 1,
                  },
                  startValue:
                      _previousOutput ??
                      switch (metric) {
                        EnduranceMetric.speed => 8,
                        EnduranceMetric.power => 100,
                        _ => 5,
                      },
                  hint: switch (_previousOutput) {
                    final output? => metric.formatPlain(output),
                    null => '–',
                  },
                  decimal: metric == EnduranceMetric.speed,
                ),
        if (equipment.hasIncline)
          NumberField.large(
            label: tr('Nachylenie (%)', 'Incline (%)'),
            controller: _incline,
            step: 0.5,
            decimal: true,
          ),
        if (equipment == EnduranceEquipment.stairs)
          NumberField.large(
            label: tr(
              'Kroki na minutę z ekranu (opcjonalnie)',
              'Steps per minute from the screen (optional)',
            ),
            controller: _steps,
            startValue: 80,
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
          child: Text(
            tr('Wysiłek całego treningu (RPE)', 'Effort of the workout (RPE)'),
            style: theme.textTheme.titleMedium,
          ),
        ),
        EffortChoice(
          value: _effort,
          onChanged: (effort) => setState(() => _effort = effort),
        ),
        if (_error case final error?)
          Text(error, style: TextStyle(color: theme.colorScheme.error)),
      ],
    );
  }

  /// Czas na 500 m ma dwukropek, więc przyciski − i + nic by nie dały.
  Widget _splitField(ThemeData theme, EnduranceMetric metric) => Card(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Column(
        children: [
          TextField(
            controller: _output,
            onTap: () => selectAll(_output),
            textAlign: TextAlign.center,
            style: theme.textTheme.displayMedium,
            keyboardType: TextInputType.datetime,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[0-9:.,]')),
            ],
            decoration: InputDecoration(
              hintText: metric.formatPlain(_previousOutput ?? 125),
              filled: false,
              isDense: true,
              contentPadding: EdgeInsets.zero,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            metric.label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
  );
}

/// RPE od 1 do 10; ponowne dotknięcie usuwa wybór.
class EffortChoice extends StatelessWidget {
  const EffortChoice({super.key, required this.value, required this.onChanged});

  final int? value;
  final ValueChanged<int?> onChanged;

  /// Co znaczy [effort], żeby nie trzeba było znać skali.
  static String describe(int effort) => switch (effort) {
    <= 2 => tr('bardzo lekko', 'very easy'),
    <= 4 => tr('lekko', 'easy'),
    <= 6 => tr('umiarkowanie', 'moderate'),
    <= 8 => tr('ciężko', 'hard'),
    9 => tr('bardzo ciężko', 'very hard'),
    _ => tr('maksymalnie', 'maximal'),
  };

  @override
  Widget build(BuildContext context) => Column(
    spacing: 6,
    children: [
      for (final start in const [1, 6])
        Row(
          spacing: 6,
          children: [
            for (var effort = start; effort < start + 5; effort++)
              Expanded(
                child: ChoiceBox(
                  label: '$effort',
                  tooltip: 'RPE $effort: ${describe(effort)}',
                  isSelected: effort == value,
                  onTap: () => onChanged(effort == value ? null : effort),
                ),
              ),
          ],
        ),
      Text(
        value == null
            ? tr('1 bardzo lekko, 10 maksymalnie', '1 very easy, 10 maximal')
            : '$value: ${describe(value!)}',
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    ],
  );
}
