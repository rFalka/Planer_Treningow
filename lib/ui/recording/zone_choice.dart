import 'package:material_ui/material_ui.dart';

import '../../domain/heart_rate_zones.dart';
import '../../domain/language.dart';

/// Strefy tętna do analizy i to, skąd są.
typedef ZoneChoice = ({String source, HeartRateZones? zones});

/// Strefy, od których zaczyna się analiza.
///
/// Plik mógł przyjść od kogoś innego, więc pierwsze są strefy zapisane
/// w zegarku. Własne wygrywają tylko przy tym samym tętnie maksymalnym, bo
/// wtedy to najpewniej własny trening, a granice w aplikacji są te, których
/// ktoś naprawdę używa.
ZoneChoice firstZones({
  required HeartRateZones? fromFile,
  required HeartRateZones? own,
}) => fromFile != null && fromFile.max != own?.max
    ? (source: zonesFromFile, zones: fromFile)
    : (source: ownZones, zones: own);

String get zonesFromFile => tr('Strefy z zegarka', 'Zones from the watch');
String get ownZones => tr('Moje strefy', 'My zones');

/// Pyta, których stref użyć; `null`, gdy użytkownik zamknął okno. Wybór
/// z pustymi strefami znaczy „wpiszę inne”.
Future<ZoneChoice?> chooseZones(
  BuildContext context, {
  required List<ZoneChoice> choices,
  required ZoneChoice current,
}) => showModalBottomSheet<ZoneChoice>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => SafeArea(
    child: ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: 12),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          child: Text(
            tr('Których stref użyć?', 'Which zones to use?'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        for (final choice in choices)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
            title: Text(choice.source),
            subtitle: Text(
              tr(
                'maksymalne ${choice.zones!.max}',
                'maximum ${choice.zones!.max}',
              ),
            ),
            trailing: choice == current
                ? const Icon(Icons.check_rounded)
                : null,
            onTap: () => Navigator.of(context).pop(choice),
          ),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
          title: Text(tr('Wpisz inne…', 'Enter others…')),
          subtitle: Text(tr('tylko do tego pliku', 'for this file only')),
          onTap: () => Navigator.of(
            context,
          ).pop((source: tr('Wpisane strefy', 'Entered zones'), zones: null)),
        ),
      ],
    ),
  ),
);
