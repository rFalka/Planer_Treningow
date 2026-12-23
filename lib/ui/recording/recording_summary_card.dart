import 'package:material_ui/material_ui.dart';

import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../../domain/recording/channel.dart';
import '../../domain/recording/recording.dart';
import '../formatting.dart';
import '../widgets/stat_tile.dart';

/// Najważniejsze liczby z całego zapisu.
class RecordingSummaryCard extends StatelessWidget {
  const RecordingSummaryCard(this.recording, {super.key});

  final Recording recording;

  @override
  Widget build(BuildContext context) {
    final activity = recording.activity;
    final pauses = recording.pausesIn();
    final meters = recording.metersIn();
    String? average(Channel channel) => switch (recording.average(channel)) {
      final value? => channel.format(value, activity),
      null => null,
    };
    final tiles = [
      (tr('Czas', 'Time'), formatClock(recording.length)),
      if (pauses >= const Duration(seconds: 30))
        (tr('W tym pauzy', 'Of which paused'), formatClock(pauses)),
      if (meters != null && meters > 0)
        (tr('Dystans', 'Distance'), formatDistance(meters)),
      for (final channel in const [
        Channel.speed,
        Channel.power,
        Channel.heartRate,
        Channel.cadence,
      ])
        if (average(channel) case final value?)
          (channel.labelIn(activity), value),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Wrap(
          spacing: 26,
          runSpacing: 12,
          children: [
            for (final (label, value) in tiles)
              StatTile(label: label, value: value),
          ],
        ),
      ),
    );
  }
}
