import 'package:material_ui/material_ui.dart';

import '../domain/formatting.dart';
import '../domain/progress.dart';
import 'theme.dart';
import 'widgets/large_title_bar.dart';
import 'widgets/number_field.dart';
import 'widgets/reserve_chips.dart';

/// Szacowany 1RM z jednej serii i tabela ciężarów na 1–10 powtórzeń.
///
/// Liczy tym samym wzorem co wykres ćwiczenia, więc wyniki się zgadzają.
class OneRepMaxScreen extends StatefulWidget {
  const OneRepMaxScreen({super.key});

  @override
  State<OneRepMaxScreen> createState() => _OneRepMaxScreenState();
}

class _OneRepMaxScreenState extends State<OneRepMaxScreen> {
  final _weight = TextEditingController();
  final _reps = TextEditingController();
  int? _reserve;

  @override
  void initState() {
    super.initState();
    for (final controller in [_weight, _reps]) {
      controller.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _weight.dispose();
    _reps.dispose();
    super.dispose();
  }

  /// `null`, dopóki pola nie mają sensownych wartości.
  double? get _oneRepMax {
    final weight = parseNumber(_weight.text);
    final reps = int.tryParse(_reps.text.trim());
    if (weight == null || weight <= 0 || reps == null || reps < 1) {
      return null;
    }
    if (reps + (_reserve ?? 0) > 30) return null;
    return estimateOneRepMax(weight, reps, reserve: _reserve ?? 0);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final max = _oneRepMax;
    return Scaffold(
      appBar: const LargeTitleBar(title: 'Kalkulator 1RM'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 24),
        children: [
          NumberField.large(
            label: 'Ciężar (kg)',
            controller: _weight,
            step: 2.5,
            startValue: 20,
            decimal: true,
          ),
          const SizedBox(height: 12),
          NumberField.large(
            label: 'Powtórzenia',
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
              'Wpisz ciężar i liczbę powtórzeń z jednej serii. RIR jest '
              'opcjonalny: doliczy się do powtórzeń.',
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
                    Text('Szacowany 1RM', style: muted),
                    Text(
                      '${formatEstimatedWeight(max)} kg',
                      style: theme.textTheme.displaySmall,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            _RepsTable(oneRepMax: max),
            const SizedBox(height: 12),
            Text(
              'Wzór Epleya z doliczonym RIR: '
              'ciężar × (1 + (powt. + RIR) / 30). Ciężary w tabeli są '
              'do upadku mięśniowego, zaokrąglone do 0,5 kg.',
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
  const _RepsTable({required this.oneRepMax});

  final double oneRepMax;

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
                        '$reps powt.',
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
                        '${formatEstimatedWeight(weightForReps(oneRepMax, reps))} kg',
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
