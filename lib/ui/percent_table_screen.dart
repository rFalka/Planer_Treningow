import 'package:material_ui/material_ui.dart';

import '../domain/effort_scale.dart';
import '../domain/formatting.dart';
import '../domain/language.dart';
import '../domain/percent_table.dart';
import 'theme.dart';
import 'widgets/effort_grid.dart';
import 'widgets/large_title_bar.dart';
import 'widgets/number_field.dart';
import 'widgets/numbers_table.dart';
import 'widgets/segmented_pills.dart';

/// Tabela % 1RM w dwóch widokach: od procentu do powtórzeń i od powtórzeń
/// z zapasem do procentu. Z podanym 1RM pokazuje też kilogramy.
class PercentTableScreen extends StatefulWidget {
  const PercentTableScreen({super.key, this.oneRepMaxKg});

  /// 1RM na start, np. z kalkulatora; `null`, gdy wpisze go użytkownik.
  final double? oneRepMaxKg;

  @override
  State<PercentTableScreen> createState() => _PercentTableScreenState();
}

class _PercentTableScreenState extends State<PercentTableScreen> {
  late final _max = TextEditingController(
    text: switch (widget.oneRepMaxKg) {
      final kilograms? => formatEstimatedWeight(kilograms),
      null => '',
    },
  );

  bool _startsFromReps = false;
  EffortUnit _unit = EffortUnit.rir;

  @override
  void initState() {
    super.initState();
    _max.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _max.dispose();
    super.dispose();
  }

  /// `null`, dopóki pole jest puste albo bez sensu.
  double? get _oneRepMax => switch (parseNumber(_max.text)) {
    final kilograms? when kilograms > 0 && kilograms <= 1000 => kilograms,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Scaffold(
      appBar: LargeTitleBar(title: tr('Tabela % 1RM', '% 1RM table')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: NumberField(
                label: tr('Twój 1RM (kg)', 'Your 1RM (kg)'),
                controller: _max,
                step: 2.5,
                startValue: 100,
                hint: 'kg',
                decimal: true,
              ),
            ),
          ),
          const SizedBox(height: 12),
          SegmentedPills(
            labels: [
              tr('Od procentu', 'By percentage'),
              tr('Od powtórzeń', 'By reps'),
            ],
            selected: _startsFromReps ? 1 : 0,
            onSelected: (index) => setState(() => _startsFromReps = index == 1),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: _startsFromReps
                  ? EffortGrid(
                      oneRepMaxKg: _oneRepMax,
                      unit: _unit,
                      onUnitChanged: (unit) => setState(() => _unit = unit),
                    )
                  : _percentTable(),
            ),
          ),
          const SizedBox(height: 12),
          Text(_startsFromReps ? _repsNote : _percentNote, style: muted),
          const SizedBox(height: 8),
          Text(
            tr(
              'W ćwiczeniach z masą ciała wpisz 1RM razem z masą ciała, a od '
                  'wyniku ją odejmij.',
              'For body-weight exercises enter the 1RM with your body weight '
                  'included, and subtract it from the result.',
            ),
            style: muted,
          ),
        ],
      ),
    );
  }

  Widget _percentTable() {
    final max = _oneRepMax;
    return NumbersTable(
      title: tr('% 1RM', '% 1RM'),
      headers: [
        tr('Ciężar (kg)', 'Weight (kg)'),
        tr('Powt. ze wzoru', 'Reps (formula)'),
        tr('Zwykle robi się', 'Usually done'),
      ],
      rows: [
        for (final row in PercentRow.all)
          (
            label: '${row.percent}%',
            cells: [
              max == null ? '–' : formatEstimatedWeight(max * row.share),
              '${row.formulaReps}',
              row.observed?.toString() ?? '1',
            ],
          ),
      ],
      toneOf: (_, column) => switch (column) {
        0 => NumberTone.strong,
        1 => NumberTone.plain,
        _ => NumberTone.quiet,
      },
    );
  }

  static String get _percentNote => tr(
    'Powtórzenia do upadku. „Ze wzoru” to wzór Epleya, ten sam co '
        'w kalkulatorze 1RM i u asystenta. „Zwykle robi się” to zakres, '
        'w którym mieści się mniej więcej dwie trzecie ludzi, z 952 testów '
        '(Nuzzo i in. 2024). Na maszynie do nóg wychodzi więcej powtórzeń.',
    'Reps to failure. “Formula” is the Epley formula, the same as in the 1RM '
        'calculator and the assistant. “Usually done” is the range that '
        'covers about two thirds of people, from 952 tests (Nuzzo et al. '
        '2024). The leg press allows more reps.',
  );

  static String get _repsNote => tr(
    'Procent 1RM, przy którym po tylu powtórzeniach zostaje podany zapas, '
        'a pod nim ciężar w kg, zaokrąglony do 0,5. Wzór Epleya, ten sam co '
        'w kalkulatorze 1RM.',
    'The percentage of 1RM at which that many reps leave the given reserve, '
        'and below it the weight in kg, rounded to 0.5. The Epley formula, '
        'the same as in the 1RM calculator.',
  );
}
