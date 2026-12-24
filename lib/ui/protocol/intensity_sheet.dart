import 'package:material_ui/material_ui.dart';

import '../../domain/endurance_equipment.dart';
import '../../domain/errors.dart';
import '../../domain/intensity.dart';
import '../../domain/intensity_targets.dart';
import '../../domain/language.dart';
import '../settings_controller.dart';
import '../theme.dart';
import '../widgets/choice_box.dart';
import '../widgets/choice_pill.dart';
import '../widgets/endurance_result_form.dart';

/// Pyta o intensywność odcinka. Zwraca wybór, w którym `null` znaczy „bez
/// podania”, a samo `null`, gdy użytkownik zamknął okno.
///
/// [isOptional] dodaje możliwość niepodawania jej, np. w przerwie.
Future<({Intensity? intensity})?> chooseIntensity(
  BuildContext context, {
  required String title,
  required Intensity? current,
  required bool isOptional,
}) => showModalBottomSheet<({Intensity? intensity})>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (_) =>
      _IntensitySheet(title: title, current: current, isOptional: isOptional),
);

/// Miara, w której wpisuje się liczbę.
enum _Measure {
  heartRate,
  thresholdPower,
  speed,
  power,
  level,
  split;

  /// Miara z [intensity]; `null`, gdy to strefa, RPE albo słowa.
  static _Measure? of(Intensity? intensity) => switch (intensity) {
    HeartRateIntensity() => heartRate,
    ThresholdIntensity() => thresholdPower,
    ExactIntensity(:final metric) => switch (metric) {
      EnduranceMetric.speed => speed,
      EnduranceMetric.power => power,
      EnduranceMetric.level => level,
      EnduranceMetric.split => split,
    },
    _ => null,
  };

  String get label => switch (this) {
    heartRate => tr('% tętna maks.', '% max HR'),
    thresholdPower => '% FTP',
    speed => 'km/h',
    power => tr('waty', 'watts'),
    level => tr('poziom', 'level'),
    split => tr('czas na 500 m', 'time per 500 m'),
  };

  String get hint => switch (this) {
    heartRate => tr('np. 70', 'e.g. 70'),
    thresholdPower => tr('np. 90', 'e.g. 90'),
    speed => tr('np. 10,5', 'e.g. 10.5'),
    power => tr('np. 200', 'e.g. 200'),
    level => tr('np. 8', 'e.g. 8'),
    split => tr('np. 2:05', 'e.g. 2:05'),
  };

  /// Liczba z [intensity] do pola.
  static String textOf(Intensity? intensity) => switch (intensity) {
    HeartRateIntensity(:final percent) ||
    ThresholdIntensity(:final percent) => '$percent',
    ExactIntensity(:final metric, :final value) => metric.formatPlain(value),
    _ => '',
  };

  Intensity read(String text) => switch (this) {
    heartRate => HeartRateIntensity(_percent(text)),
    thresholdPower => ThresholdIntensity(_percent(text)),
    speed => _exact(EnduranceMetric.speed, text),
    power => _exact(EnduranceMetric.power, text),
    level => _exact(EnduranceMetric.level, text),
    split => _exact(EnduranceMetric.split, text),
  };

  static int _percent(String text) =>
      int.tryParse(text.trim()) ??
      (throw ValidationException(
        tr('Wpisz liczbę bez przecinka.', 'Enter a whole number.'),
      ));

  static Intensity _exact(EnduranceMetric metric, String text) =>
      ExactIntensity(metric, metric.parse(text));
}

class _IntensitySheet extends StatefulWidget {
  const _IntensitySheet({
    required this.title,
    required this.current,
    required this.isOptional,
  });

  final String title;
  final Intensity? current;
  final bool isOptional;

  @override
  State<_IntensitySheet> createState() => _IntensitySheetState();
}

class _IntensitySheetState extends State<_IntensitySheet> {
  late _Measure? _measure = _Measure.of(widget.current);
  late final _value = TextEditingController(
    text: _Measure.textOf(widget.current),
  );
  String? _error;

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  void _choose(Intensity? intensity) =>
      Navigator.of(context).pop((intensity: intensity));

  void _enter() {
    try {
      _choose(_measure!.read(_value.text));
    } on ValidationException catch (error) {
      setState(() => _error = error.message);
    }
  }

  void _select(_Measure measure) => setState(() {
    if (measure != _measure) _value.clear();
    _measure = measure;
    _error = null;
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        screenPadding,
        0,
        screenPadding,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Text(widget.title, style: theme.textTheme.titleLarge),
          _zones(theme),
          _words(theme),
          _heading(
            theme,
            tr('Odczuwany wysiłek (RPE)', 'Perceived effort (RPE)'),
          ),
          _efforts(theme),
          _heading(theme, tr('Dokładna wartość', 'Exact value')),
          _measures(theme),
          if (_measure case final measure?) _number(theme, measure),
        ],
      ),
    );
  }

  Widget _heading(ThemeData theme, String text) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(
      text,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    ),
  );

  /// Strefy z zakresem tętna, jeśli jest podane w ustawieniach.
  Widget _zones(ThemeData theme) {
    final targets =
        SettingsScope.maybeOf(context)?.current.intensityTargets ??
        const IntensityTargets();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        for (var zone = 1; zone <= 5; zone++)
          Expanded(
            child: Column(
              spacing: 4,
              children: [
                _box(theme, 'Z$zone', ZoneIntensity(zone)),
                if (targets.zones?.rangeOf(zone) case final range?)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(range, style: theme.textTheme.bodySmall),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _words(ThemeData theme) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final intensity in [
        const TargetIntensity(),
        const AllOutIntensity(),
        if (widget.isOptional) null,
      ])
        ChoicePill(
          label: intensity?.label ?? tr('bez podania', 'not given'),
          isSelected: _measure == null && widget.current == intensity,
          background: theme.colorScheme.surfaceContainerHighest,
          onTap: () => _choose(intensity),
        ),
    ],
  );

  Widget _efforts(ThemeData theme) => Column(
    spacing: 8,
    children: [
      for (final start in const [1, 6])
        Row(
          spacing: 8,
          children: [
            for (var effort = start; effort < start + 5; effort++)
              Expanded(
                child: _box(
                  theme,
                  '$effort',
                  PerceivedIntensity(effort),
                  tooltip: 'RPE $effort: ${EffortChoice.describe(effort)}',
                ),
              ),
          ],
        ),
    ],
  );

  Widget _box(
    ThemeData theme,
    String label,
    Intensity? intensity, {
    String? tooltip,
  }) => ChoiceBox(
    label: label,
    tooltip: tooltip ?? label,
    isSelected: _measure == null && widget.current == intensity,
    background: theme.colorScheme.surfaceContainerHighest,
    onTap: () => _choose(intensity),
  );

  Widget _measures(ThemeData theme) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final measure in _Measure.values)
        ChoicePill(
          label: measure.label,
          isSelected: measure == _measure,
          background: theme.colorScheme.surfaceContainerHighest,
          onTap: () => _select(measure),
        ),
    ],
  );

  Widget _number(ThemeData theme, _Measure measure) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 10,
    children: [
      Expanded(
        child: TextField(
          // Nowa miara to nowe pole, więc od razu można pisać.
          key: ValueKey(measure),
          controller: _value,
          autofocus: _value.text.isEmpty,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onSubmitted: (_) => _enter(),
          decoration: InputDecoration(
            labelText: measure.label,
            floatingLabelBehavior: FloatingLabelBehavior.always,
            hintText: measure.hint,
            fillColor: theme.colorScheme.surfaceContainerHighest,
            errorText: _error,
            errorMaxLines: 3,
          ),
        ),
      ),
      FilledButton(
        onPressed: _enter,
        style: FilledButton.styleFrom(minimumSize: const Size(64, 58)),
        child: Text(tr('Ustaw', 'Set')),
      ),
    ],
  );
}
