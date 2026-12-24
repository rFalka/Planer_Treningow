import 'package:material_ui/material_ui.dart';

import '../../domain/app_settings.dart';
import '../../domain/heart_rate_zones.dart';
import '../../domain/language.dart';
import '../../domain/stair_machine.dart';
import '../heart_rate_screen.dart';
import 'grouped_card.dart';
import 'threshold_power_dialog.dart';
import 'tile_description.dart';

/// Ustawienia treningu wytrzymałościowego: strefy tętna, moc progowa i schody
/// z siłowni.
class EnduranceSettings extends StatelessWidget {
  const EnduranceSettings({
    super.key,
    required this.current,
    required this.onChanged,
  });

  final AppSettings current;
  final ValueChanged<AppSettings> onChanged;

  Future<void> _enterPower(BuildContext context) async {
    final entered = await showThresholdPowerDialog(
      context,
      initial: current.thresholdPower,
    );
    if (entered != null) onChanged(current.withThresholdPower(entered.power));
  }

  Future<void> _chooseMachine(BuildContext context) async {
    final chosen = await showDialog<({StairMachine? machine})>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: Text(tr('Schody na siłowni', 'Stair climber at your gym')),
        children: [
          for (final machine in [...StairMachine.values, null])
            SimpleDialogOption(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              onPressed: () => Navigator.of(dialog).pop((machine: machine)),
              child: Row(
                spacing: 12,
                children: [
                  Icon(
                    machine == current.stairMachine
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    size: 22,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          machine?.label ??
                              tr('Nie używam schodów', 'I do not use one'),
                        ),
                        if (machine != null)
                          Text(
                            machine.levels ??
                                tr(
                                  'potrzebne kroki na minutę z ekranu',
                                  'needs steps per minute from the screen',
                                ),
                            style: Theme.of(dialog).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(dialog)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    if (chosen != null) onChanged(current.withStairMachine(chosen.machine));
  }

  @override
  Widget build(BuildContext context) => GroupedCard(
    children: [
      ListTile(
        title: Text(tr('Strefy tętna', 'Heart rate zones')),
        subtitle: TileDescription(_describe(current.heartRateZones)),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => Navigator.of(context).push(HeartRateScreen.own(context)),
      ),
      ListTile(
        title: Text(tr('Moc progowa (FTP)', 'Threshold power (FTP)')),
        subtitle: TileDescription(switch (current.thresholdPower) {
          final power? => '$power W',
          null => tr(
            'Nie podano: przy „% FTP” nie widać watów.',
            'Not set: “% FTP” shows no watts.',
          ),
        }),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => _enterPower(context),
      ),
      ListTile(
        title: Text(tr('Schody na siłowni', 'Stair climber at your gym')),
        subtitle: TileDescription(
          current.stairMachine?.label ??
              tr(
                'Nie wybrano: aplikacja nie policzy przewyższenia.',
                'Not chosen: the app cannot work out the elevation.',
              ),
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => _chooseMachine(context),
      ),
    ],
  );

  static String _describe(HeartRateZones? zones) => zones == null
      ? tr(
          'Nie podano: przy strefie nie widać zakresu tętna.',
          'Not set: zones show no heart rate range.',
        )
      : tr(
          'Maksymalne ${zones.max}, Z2 to '
              '${formatHeartRate(zones.rangeOf(2))}',
          'Maximum ${zones.max}, Z2 is ${formatHeartRate(zones.rangeOf(2))}',
        );
}
