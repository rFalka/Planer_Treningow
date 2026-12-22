import 'package:material_ui/material_ui.dart';

import '../domain/app_settings.dart';
import '../domain/errors.dart';
import '../domain/formatting.dart';
import '../domain/language.dart';
import '../domain/plates.dart';
import 'settings_controller.dart';
import 'theme.dart';
import 'widgets/choice_box.dart';
import 'widgets/grouped_card.dart';
import 'widgets/large_title_bar.dart';
import 'widgets/loaded_bar_view.dart';
import 'widgets/number_field.dart';
import 'widgets/segmented_pills.dart';
import 'widgets/tile_description.dart';

/// Jakie talerze założyć na sztangę, żeby dostać zadany ciężar.
class PlateCalculatorScreen extends StatefulWidget {
  const PlateCalculatorScreen({super.key});

  @override
  State<PlateCalculatorScreen> createState() => _PlateCalculatorScreenState();
}

class _PlateCalculatorScreenState extends State<PlateCalculatorScreen> {
  final _weight = TextEditingController(text: '60');
  double _bar = standardBar;

  @override
  void initState() {
    super.initState();
    _weight.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _weight.dispose();
    super.dispose();
  }

  /// Zapamiętuje talerze z siłowni, żeby nie zaznaczać ich za każdym razem.
  Future<void> _togglePlate(AppSettings settings, double plate) async {
    final messenger = ScaffoldMessenger.of(context);
    final missing = settings.missingPlates.contains(plate)
        ? settings.missingPlates.difference({plate})
        : {...settings.missingPlates, plate};
    try {
      await SettingsScope.of(context)
          .change(settings.withMissingPlates(missing));
    } on AppException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = SettingsScope.of(context).current;
    return Scaffold(
      appBar: LargeTitleBar(
        title: tr('Kalkulator talerzy', 'Plate calculator'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 24),
        children: [
          NumberField.large(
            label: tr('Ciężar ze sztangą (kg)', 'Weight with the bar (kg)'),
            controller: _weight,
            step: 2.5,
            startValue: _bar,
            decimal: true,
          ),
          _title(theme, tr('Sztanga', 'Bar')),
          SegmentedPills(
            labels: [for (final bar in barWeights) '${formatWeight(bar)} kg'],
            selected: barWeights.indexOf(_bar),
            onSelected: (index) => setState(() => _bar = barWeights[index]),
          ),
          const SizedBox(height: 20),
          ..._result(theme, settings),
          _title(
            theme,
            tr('Talerze na siłowni', 'Plates at your gym'),
            tr(
              'Odznacz te, których nie ma.',
              'Turn off the ones it does not have.',
            ),
          ),
          Row(
            spacing: 6,
            children: [
              for (final plate in standardPlates)
                Expanded(
                  child: ChoiceBox(
                    label: formatWeight(plate),
                    tooltip: tr(
                      'Talerz ${formatWeight(plate)} kg',
                      '${formatWeight(plate)} kg plate',
                    ),
                    isSelected: !settings.missingPlates.contains(plate),
                    onTap: () => _togglePlate(settings, plate),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _title(ThemeData theme, String title, [String? description]) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TileDescription.gap,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            if (description != null) Text(description, style: _muted(theme)),
          ],
        ),
      );

  static TextStyle? _muted(ThemeData theme) => theme.textTheme.bodyMedium
      ?.copyWith(color: theme.colorScheme.onSurfaceVariant);

  List<Widget> _result(ThemeData theme, AppSettings settings) {
    final total = parseNumber(_weight.text);
    if (total == null) {
      return [
        Text(
          tr(
            'Wpisz ciężar, który ma być na sztandze.',
            'Enter the weight you want on the bar.',
          ),
          style: _muted(theme),
        ),
      ];
    }
    final PlateSolution solution;
    try {
      solution = PlateCalculator(
        barKg: _bar,
        plates: standardPlates.where(
          (plate) => !settings.missingPlates.contains(plate),
        ),
      ).solve(total);
    } on ValidationException catch (error) {
      return [Text(error.message, style: _muted(theme))];
    }
    if (solution.exact case final exact?) return [_LoadedBarCard(exact)];
    final bar = formatWeight(_bar);
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
        child: Text(
          total < _bar
              ? tr(
                  'Sama sztanga waży $bar kg.',
                  'The bar alone weighs $bar kg.',
                )
              : tr(
                  'Z tych talerzy nie da się złożyć ${formatWeight(total)} kg. '
                      'Najbliżej:',
                  'These plates cannot make ${formatWeight(total)} kg. '
                      'Closest:',
                ),
          style: _muted(theme),
        ),
      ),
      GroupedCard(
        children: [
          for (final close in [solution.lighter, solution.heavier].nonNulls)
            ListTile(
              title: Text('${formatWeight(close.totalKg)} kg'),
              subtitle: TileDescription(describePlates(close)),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _weight.text = formatWeight(close.totalKg),
            ),
        ],
      ),
    ];
  }
}

/// Talerze na jednej stronie, np. „2 × 25 + 5 kg na stronę”.
String describePlates(LoadedBar bar) {
  if (bar.platesPerSide.isEmpty) {
    return tr('Bez talerzy', 'No plates');
  }
  final plates = [
    for (final (plate, count) in bar.counted)
      count == 1 ? formatWeight(plate) : '$count × ${formatWeight(plate)}',
  ].join(' + ');
  return tr('$plates kg na stronę', '$plates kg per side');
}

/// Rysunek i opis sztangi z dokładnym ciężarem.
class _LoadedBarCard extends StatelessWidget {
  const _LoadedBarCard(this.bar);

  final LoadedBar bar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final barKg = formatWeight(bar.barKg);
    final total = formatWeight(bar.totalKg);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 18, 0, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LoadedBarView(bar),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: TileDescription.gap,
                children: [
                  Text(describePlates(bar), style: theme.textTheme.titleLarge),
                  Text(
                    tr(
                      'Razem $total kg ze sztangą $barKg kg',
                      '$total kg in total with the $barKg kg bar',
                    ),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
