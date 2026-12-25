import 'package:material_ui/material_ui.dart';

import '../domain/formatting.dart';
import '../domain/language.dart';
import '../domain/progress.dart';
import 'percent_table_screen.dart';
import 'theme.dart';
import 'widgets/large_title_bar.dart';
import 'widgets/number_field.dart';
import 'widgets/reserve_chips.dart';
import 'widgets/segmented_pills.dart';

/// Szacowany 1RM z jednej serii i tabela ciężarów na 1–10 powtórzeń.
///
/// Liczy tym samym wzorem co wykres ćwiczenia, więc wyniki się zgadzają.
class OneRepMaxScreen extends StatefulWidget {
  const OneRepMaxScreen({super.key, this.loadBodyWeight});

  /// Ostatnio wpisana masa ciała do podpowiedzi; `null` bez podpowiedzi.
  final Future<double?> Function()? loadBodyWeight;

  @override
  State<OneRepMaxScreen> createState() => _OneRepMaxScreenState();
}

class _OneRepMaxScreenState extends State<OneRepMaxScreen> {
  final _weight = TextEditingController();
  final _reps = TextEditingController();
  final _body = TextEditingController();
  int? _reserve;

  /// Ćwiczenie z masą ciała: ciężar to masa ciała plus obciążenie.
  bool _withBody = false;

  @override
  void initState() {
    super.initState();
    for (final controller in [_weight, _reps, _body]) {
      controller.addListener(() => setState(() {}));
    }
    _suggestBodyWeight();
  }

  Future<void> _suggestBodyWeight() async {
    final double? body;
    try {
      body = await widget.loadBodyWeight?.call();
    } on Exception {
      return;
    }
    if (body != null && mounted && _body.text.isEmpty) {
      _body.text = formatWeight(body);
    }
  }

  @override
  void dispose() {
    _weight.dispose();
    _reps.dispose();
    _body.dispose();
    super.dispose();
  }

  /// Masa ciała w trybie z masą ciała; `null` poza nim albo bez wpisu.
  double? get _bodyWeight {
    final body = parseNumber(_body.text);
    return _withBody && body != null && body >= 20 && body <= 400 ? body : null;
  }

  /// `null`, dopóki pola nie mają sensownych wartości.
  double? get _oneRepMax {
    final reps = int.tryParse(_reps.text.trim());
    if (reps == null || reps < 1 || reps + (_reserve ?? 0) > 30) return null;
    final double load;
    if (_withBody) {
      final body = _bodyWeight;
      // Puste obciążenie to sama masa ciała.
      final added = _weight.text.trim().isEmpty
          ? 0.0
          : parseNumber(_weight.text);
      if (body == null || added == null || added < 0) return null;
      load = body + added;
    } else {
      final weight = parseNumber(_weight.text);
      if (weight == null || weight <= 0) return null;
      load = weight;
    }
    return estimateOneRepMax(load, reps, reserve: _reserve ?? 0);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final max = _oneRepMax;
    return Scaffold(
      appBar: LargeTitleBar(title: tr('Kalkulator 1RM', '1RM calculator')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 24),
        children: [
          SegmentedPills(
            labels: [
              tr('Ze sztangą', 'Barbell'),
              tr('Z masą ciała', 'Body weight'),
            ],
            selected: _withBody ? 1 : 0,
            onSelected: (index) => setState(() => _withBody = index == 1),
          ),
          const SizedBox(height: 12),
          if (_withBody) ...[
            NumberField.large(
              label: tr('Masa ciała (kg)', 'Body weight (kg)'),
              controller: _body,
              step: 0.5,
              startValue: 70,
              decimal: true,
            ),
            const SizedBox(height: 12),
          ],
          NumberField.large(
            label: _withBody
                ? tr('Obciążenie (kg)', 'Added weight (kg)')
                : tr('Ciężar (kg)', 'Weight (kg)'),
            controller: _weight,
            step: _withBody ? 1.25 : 2.5,
            startValue: _withBody ? 0 : 20,
            decimal: true,
          ),
          const SizedBox(height: 12),
          NumberField.large(
            label: tr('Powtórzenia', 'Reps'),
            controller: _reps,
            startValue: 5,
          ),
          const SizedBox(height: 12),
          ReserveChips(
            label: 'RIR',
            value: _reserve,
            onChanged: (value) => setState(() => _reserve = value),
          ),
          const SizedBox(height: 20),
          if (max == null)
            Text(
              _withBody
                  ? tr(
                      'Wpisz masę ciała, obciążenie i liczbę powtórzeń z jednej '
                          'serii. Bez obciążenia liczy się sama masa ciała.',
                      'Enter your body weight, the added weight and the reps '
                          'from one set. Without added weight only body weight '
                          'counts.',
                    )
                  : tr(
                      'Wpisz ciężar i liczbę powtórzeń z jednej serii. RIR '
                          'jest opcjonalny: doliczy się do powtórzeń.',
                      'Enter the weight and reps from one set. RIR is optional: '
                          'it is added to the reps.',
                    ),
              style: muted,
            )
          else ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(tr('Szacowany 1RM', 'Estimated 1RM'), style: muted),
                    Text(
                      '${formatEstimatedWeight(max)} kg',
                      style: theme.textTheme.displaySmall,
                    ),
                    if (_bodyWeight case final body?)
                      Text(
                        tr(
                          'Masa ciała ${formatWeight(body)} kg, obciążenie '
                              '${formatSignedWeight(max - body)}',
                          'Body weight ${formatWeight(body)} kg, added weight '
                              '${formatSignedWeight(max - body)}',
                        ),
                        style: muted,
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            _RepsTable(oneRepMax: max, bodyWeight: _bodyWeight),
            const SizedBox(height: 12),
            // Z masą ciała tabela musiałaby liczyć obciążenie, a nie ciężar.
            if (!_withBody) ...[
              FilledButton.tonalIcon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PercentTableScreen(oneRepMaxKg: max),
                  ),
                ),
                icon: const Icon(Icons.percent_rounded),
                label: Text(tr('Tabela % tego 1RM', '% table for this 1RM')),
              ),
              const SizedBox(height: 12),
            ],
            Text(
              tr(
                'Wzór Epleya z doliczonym RIR: '
                    'ciężar × (1 + (powt. + RIR) / 30). Ciężary w tabeli są '
                    'do upadku mięśniowego, zaokrąglone do 0,5 kg'
                    '${_withBody ? '; przy masie ciała to obciążenie, a minus '
                              'oznacza odciążenie, np. gumą' : ''}.',
                'Epley formula with RIR added: weight × (1 + (reps + RIR) '
                    '/ 30). Weights in the table are to muscular failure, '
                    'rounded to 0.5 '
                    'kg${_withBody ? '; with body weight they are the added weight, and a minus means assistance, e.g. a band' : ''}.',
              ),
              style: muted,
            ),
          ],
        ],
      ),
    );
  }
}

/// Ciężar na 1–10 powtórzeń do upadku przy danym 1RM.
class _RepsTable extends StatelessWidget {
  const _RepsTable({required this.oneRepMax, this.bodyWeight});

  final double oneRepMax;

  /// Przy ćwiczeniu z masą ciała tabela podaje obciążenie, czyli ciężar
  /// minus masa ciała.
  final double? bodyWeight;

  String _describe(double load) => switch (bodyWeight) {
    final body? => formatSignedWeight(load - body),
    null => '${formatEstimatedWeight(load)} kg',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        child: Column(
          children: [
            for (var reps = 1; reps <= 10; reps++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        formatReps(reps),
                        style: theme.textTheme.bodyLarge,
                      ),
                    ),
                    SizedBox(
                      width: 64,
                      child: Text(
                        '${(weightForReps(oneRepMax, reps) / oneRepMax * 100).round()}%',
                        textAlign: TextAlign.right,
                        style: muted,
                      ),
                    ),
                    SizedBox(
                      width: 96,
                      child: Text(
                        _describe(weightForReps(oneRepMax, reps)),
                        textAlign: TextAlign.right,
                        style: theme.textTheme.titleMedium,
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
