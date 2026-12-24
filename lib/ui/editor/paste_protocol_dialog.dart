import 'package:material_ui/material_ui.dart';

import '../../domain/endurance_protocol.dart';
import '../../domain/language.dart';
import '../../domain/plan_block.dart';
import '../../domain/protocol_notation.dart';
import '../../domain/protocol_table.dart';
import '../../domain/weekly_intervals.dart';
import 'paste_dialog.dart';

/// Tabela z planu razem z odczytanymi odcinkami.
typedef PastedProtocol = ({
  ProtocolTable table,
  List<ProtocolPart> warmUp,
  WeeklyIntervals main,
  List<ProtocolPart> coolDown,
});

/// Pyta o tabelę skopiowaną z PDF. [weeks] to tygodnie bloku, do którego
/// trafi; `null`, gdy plan ich nie ma.
///
/// Czyta od razu całość, bo potem w komórkach nie byłoby gdzie pokazać tekstu,
/// którego aplikacja nie rozumie.
Future<PastedProtocol?> showPasteProtocolDialog(
  BuildContext context, {
  required BlockWeeks? weeks,
}) => showPasteDialog(
  context,
  title: tr('Wklej protokół', 'Paste a protocol'),
  explanation: tr(
    'Skopiuj z planu cały wiersz tabeli: sprzęt, rozgrzewkę, tygodnie, '
        'rozchodzenie i wskazówki.',
    'Copy the whole table row from the plan: equipment, warm-up, weeks, '
        'cooldown and cues.',
  ),
  hint:
      'Warm-up:\n6 minutes Z2 pace\n'
      'Week 1: 6 x 120s, 120s recovery (Z1 pace)',
  read: (text) {
    final table = ProtocolTable.parse(text);
    return (
      table: table,
      warmUp: parseProtocolParts(table.warmUp),
      main: WeeklyIntervals.parse(table.main, weeks: weeks),
      coolDown: parseProtocolParts(table.coolDown),
    );
  },
);
