import 'package:material_ui/material_ui.dart';

import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../../domain/recording/heart_rate_spikes.dart';
import '../../domain/recording/recording_setup.dart';
import '../widgets/lighter_week_note.dart';

/// Co jest nie tak z zapisem albo co zostało w nim poprawione. Każdą poprawkę
/// da się cofnąć w tym samym miejscu.
List<Widget> correctionNotes(
  RecordingSetup setup, {
  required ValueChanged<RecordingSetup> onChanged,
}) {
  Widget action(String label, RecordingSetup next) =>
      TextButton(onPressed: () => onChanged(next), child: Text(label));
  final remove = tr('Usuń', 'Remove');
  final undo = tr('Cofnij', 'Undo');
  return [
    if (setup.isTrimmed)
      InfoNote(
        icon: Icons.content_cut_rounded,
        title: tr('Zapis jest przycięty', 'The recording is trimmed'),
        text: tr(
          'Liczby dotyczą tylko tej części.',
          'The numbers cover only this part.',
        ),
        action: action(undo, setup.untrimmed()),
      ),
    if (setup.spikes case final spikes?)
      InfoNote(
        icon: Icons.show_chart_rounded,
        title: setup.keepsSpikes
            ? tr('Nagłe skoki tętna', 'Sudden heart rate spikes')
            : tr('Skoki tętna usunięte', 'Heart rate spikes removed'),
        text: _describe(spikes),
        action: action(
          setup.keepsSpikes ? remove : undo,
          setup.withSpikes(isKept: !setup.keepsSpikes),
        ),
      ),
    if (setup.hasDoubledSteps)
      InfoNote(
        icon: Icons.stairs_rounded,
        title: setup.keepsDoubledSteps
            ? tr('Kroki jak w pliku', 'Steps as in the file')
            : tr('Kroki poprawione', 'Steps corrected'),
        text: setup.keepsDoubledSteps
            ? tr(
                'Zegarek miejscami policzył je podwójnie.',
                'The watch counted some of them twice.',
              )
            : tr(
                'Zegarek miejscami policzył je podwójnie, więc te są '
                    'podzielone na pół.',
                'The watch counted some of them twice, so those are halved.',
              ),
        action: action(
          setup.keepsDoubledSteps ? tr('Popraw', 'Correct') : undo,
          setup.withDoubledSteps(isKept: !setup.keepsDoubledSteps),
        ),
      ),
  ];
}

String _describe(HeartRateSpikes spikes) => tr(
  '${countOf(spikes.count, 'skok', 'skoki', 'skoków')}, razem '
      '${spikes.time.inSeconds} s. To zwykle błąd czujnika.',
  '${countOf(spikes.count, 'spike', 'spikes', 'spikes')}, '
      '${spikes.time.inSeconds} s in total. Usually a sensor error.',
);
