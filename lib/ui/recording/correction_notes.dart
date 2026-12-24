import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../../domain/recording/heart_rate_doubts.dart';
import '../../domain/recording/heart_rate_spikes.dart';
import '../../domain/recording/recording_setup.dart';
import '../formatting.dart';
import '../widgets/lighter_week_note.dart';

/// Co jest nie tak z zapisem albo co zostało w nim poprawione. Każdą poprawkę
/// da się cofnąć w tym samym miejscu.
List<Widget> correctionNotes(
  RecordingSetup setup, {
  required List<HeartRateDoubt> doubts,
  required ValueChanged<RecordingSetup> onChanged,
  required VoidCallback onZones,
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
    if (setup.usesWrist)
      InfoNote(
        icon: Icons.watch_rounded,
        title: tr('Tętno z nadgarstka', 'Heart rate from the wrist'),
        text: tr(
          'Liczby pomijają pomiar z pasa.',
          'The numbers leave out the chest strap.',
        ),
        action: action(undo, setup.withWrist(isUsed: false)),
      ),
    for (final doubt in doubts)
      InfoNote(
        icon: Icons.heart_broken_outlined,
        title: _titleOf(doubt),
        text: _explain(doubt),
        action: switch (doubt) {
          SensorsDisagree() => action(
            tr('Weź z nadgarstka', 'Use the wrist'),
            setup.withWrist(isUsed: true),
          ),
          AboveMaximum() => TextButton(
            onPressed: onZones,
            child: Text(tr('Zmień strefy', 'Change zones')),
          ),
          StepRhythm() || LevelJump() || BeatsMissing() => null,
        },
        isActionBelow: true,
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
      '${_describeTime(spikes.time)}. To zwykle błąd czujnika.',
  '${countOf(spikes.count, 'spike', 'spikes', 'spikes')}, '
      '${_describeTime(spikes.time)} in total. Usually a sensor error.',
);

/// Np. „14 s”, a od 100 s „5:45 min”.
String _describeTime(Duration time) =>
    time.inSeconds < 100 ? '${time.inSeconds} s' : '${formatClock(time)} min';

String _titleOf(HeartRateDoubt doubt) => switch (doubt) {
  SensorsDisagree() => tr(
    'Pas i nadgarstek się nie zgadzają',
    'The strap and the wrist disagree',
  ),
  StepRhythm() => tr('Tętno równe krokom', 'Heart rate equal to the step rate'),
  LevelJump() => tr('Tętno nagle przeskoczyło', 'The heart rate jumped'),
  BeatsMissing() => tr('Brakuje tętna', 'Heart rate is missing'),
  AboveMaximum() => tr(
    'Tętno ponad maksymalne',
    'Heart rate above the maximum',
  ),
};

String _explain(HeartRateDoubt doubt) => switch (doubt) {
  SensorsDisagree(:final difference, :final share) => tr(
    'Różnią się średnio o ${difference.round()} ud./min, a przez '
        '${_percent(share)} czasu o ponad 10. Jeden z nich się myli: suchy '
        'albo luźny pas zwykle zaniża.',
    'They differ by ${difference.round()} bpm on average, and by more than 10 '
        'for ${_percent(share)} of the time. One of them is wrong: a dry or '
        'loose strap usually reads low.',
  ),
  StepRhythm(:final range, :final beats) => tr(
    'Od ${formatClock(range.from)} do ${formatClock(range.to)} tętno '
        'przeskoczyło na $beats, czyli na tempo kroków. Zegarek mógł wziąć '
        'kroki za puls.',
    'From ${formatClock(range.from)} to ${formatClock(range.to)} the heart '
        'rate jumped to $beats, which is the step rate. The watch may have '
        'taken steps for the pulse.',
  ),
  LevelJump(:final moment, :final from, :final to, :final count) => [
    tr(
      'O ${formatClock(moment)} w kilka sekund z $from zrobiło się $to i tak '
          'zostało. Serce tak szybko się nie zmienia.',
      'At ${formatClock(moment)} it went from $from to $to within seconds and '
          'stayed there. A heart does not change that fast.',
    ),
    if (doubt.isUp)
      tr(
        'Wcześniej zegarek pewnie je zaniżał, więc średnia i czas w wysokich '
            'strefach też są zaniżone.',
        'Before that the watch probably read low, so the average and the time '
            'in the high zones are too low as well.',
      ),
    if (count > 1)
      tr(
        'Takich miejsc jest $count, to największe.',
        'There are $count such places, this one is the biggest.',
      ),
  ].join(' '),
  BeatsMissing(:final share) => tr(
    'Zegarek nie zmierzył go przez ${_percent(share)} czasu poza pauzami. '
        'Średnie i strefy liczą się z reszty.',
    'The watch did not measure it for ${_percent(share)} of the time outside '
        'pauses. Averages and zones come from the rest.',
  ),
  AboveMaximum(:final reached, :final maximum) => tr(
    'Doszło do $reached, a maksymalne jest ustawione na $maximum. Strefy, '
        'TRIMP i 90% liczą się więc od za niskiej wartości.',
    'It reached $reached, while the maximum is set to $maximum. So the zones, '
        'TRIMP and the 90% are counted from too low a value.',
  ),
};

String _percent(double share) => '${(share * 100).round()}%';
