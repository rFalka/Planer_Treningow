import 'package:material_ui/material_ui.dart';

import '../../domain/heart_rate_zones.dart';
import '../../domain/language.dart';
import '../widgets/option_card.dart';
import '../widgets/option_sheet.dart';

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
}) => showOptionSheet(
  context,
  (context) => OptionList(
    title: tr('Których stref użyć?', 'Which zones to use?'),
    children: [
      for (final choice in choices)
        OptionCard(
          title: choice.source,
          description: tr(
            'maksymalne ${choice.zones!.max}',
            'maximum ${choice.zones!.max}',
          ),
          trailing: Icon(
            choice == current
                ? Icons.check_rounded
                : Icons.chevron_right_rounded,
          ),
          onTap: () => Navigator.of(context).pop(choice),
        ),
      OptionCard(
        title: tr('Wpisz inne…', 'Enter others…'),
        description: tr('tylko do tego pliku', 'for this file only'),
        onTap: () => Navigator.of(context)
            .pop((source: tr('Wpisane strefy', 'Entered zones'), zones: null)),
      ),
    ],
  ),
);
