import 'package:material_ui/material_ui.dart';

import '../../domain/formatting.dart' show formatDecimals;
import '../../domain/language.dart';
import '../../domain/recording/aerobic_capacity.dart';
import '../formatting.dart';
import '../widgets/section_card.dart';
import '../widgets/stat_tile.dart';

/// Szacowany pułap tlenowy: jedna liczba i to, jak bardzo może się mylić.
class CapacityCard extends StatelessWidget {
  const CapacityCard(this.capacity, {super.key});

  final AerobicCapacity capacity;

  String get _source {
    final count = capacity.efforts.length;
    final climb = formatDecimals(capacity.climb, 1);
    final share = (capacity.beatsShare * 100).round();
    return tr(
      'Z ${count == 1 ? 'wysiłku' : '$count interwałów'}: $climb m w górę na '
          'minutę przy $share% tętna maksymalnego.',
      'From ${countOf(count, 'effort', 'intervals', 'intervals')}: $climb m of '
          'climb per minute at $share% of the maximum heart rate.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (low, high) = (capacity.low.round(), capacity.high.round());
    return SectionCard(
      title: tr('Szacowany VO2max', 'Estimated VO2max'),
      note: tr(
        'Zegarek nie liczy go ze schodów. Opieranie się o poręcze i za wysokie '
            'tętno maksymalne w strefach zawyżają wynik.',
        'The watch does not work it out from stairs. Leaning on the handrails '
            'and a maximum heart rate set too high make it too high.',
      ),
      children: [
        StatTile(
          label: 'ml/kg/min',
          value: tr(
            'ok. ${capacity.estimate.round()}',
            'about ${capacity.estimate.round()}',
          ),
        ),
        Text(_source, style: theme.textTheme.bodyMedium),
        Text(
          tr(
            'U jednej osoby taki szacunek myli się nawet o 20%, więc prawdziwy '
                'wynik jest zwykle między $low a $high. Dużo pewniejsza jest '
                'zmiana między takimi samymi treningami.',
            'For one person such an estimate can be 20% off, so the true value '
                'is usually between $low and $high. The change between '
                'identical workouts is much more certain.',
          ),
          style: theme.textTheme.bodyMedium,
        ),
      ],
    );
  }
}
