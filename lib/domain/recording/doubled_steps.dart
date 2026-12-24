import 'dart:math' as math;

import '../time_range.dart';
import 'aerobic_capacity.dart';
import 'channel.dart';
import 'effort_signal.dart';
import 'recording.dart';
import 'smoothing.dart';
import 'steady_segments.dart';

// Na schodach zegarek liczy kroki po wstrząsach i czasem bierze jeden krok za
// dwa. Prawdziwe tempo zdradzają dwie rzeczy: odczyty przeskakujące co chwilę
// między np. 80 i 160 oraz tętno.

/// Poprawia odczyty, które co chwilę przeskakują na dwa razy niższe: schody
/// nie zmieniają tempa tak często, więc prawdziwe są te niższe. `null`, gdy
/// nie ma czego poprawiać.
List<RecordSample>? withoutDoubledSteps(List<RecordSample> samples) {
  final moving = [
    for (final (index, sample) in samples.indexed)
      if (sample.values[Channel.cadence] case final steps? when steps > 0)
        (index: index, time: sample.time, steps: steps),
  ];
  const window = Duration(minutes: 1);
  final halved = <int>{};
  var from = 0, to = 0;
  for (final entry in moving) {
    while (entry.time.difference(moving[from].time) > window) {
      from++;
    }
    while (to < moving.length &&
        moving[to].time.difference(entry.time) <= window) {
      to++;
    }
    if (_jumpsToHalf(entry.steps, [
      for (final other in moving.getRange(from, to)) other.steps,
    ])) {
      halved.add(entry.index);
    }
  }
  if (halved.isEmpty) return null;
  return [
    for (final (index, sample) in samples.indexed)
      halved.contains(index)
          ? (
              time: sample.time,
              values: {
                ...sample.values,
                Channel.cadence: sample.values[Channel.cadence]! / 2,
              },
            )
          : sample,
  ];
}

/// Czy wśród odczytów [near] z dwóch minut tempo [steps] raz po raz spada
/// o połowę.
///
/// Sama połowa to za mało: przerwa między interwałami bywa dokładnie dwa razy
/// wolniejsza. Tyle że wtedy tempo zmienia się najwyżej co pół minuty, a
/// zegarek myli się co kilka sekund.
bool _jumpsToHalf(double steps, List<double> near) {
  bool isLike(double other, double level) => (other - level).abs() < level / 10;
  var lower = 0, jumps = 0;
  bool? wasLower;
  for (final other in near) {
    final isLower = isLike(other, steps / 2);
    if (isLower) lower++;
    if (!isLower && !isLike(other, steps)) continue;
    if (wasLower != null && wasLower != isLower) jumps++;
    wasLower = isLower;
  }
  return jumps >= 5 && lower * 5 >= near.length;
}

/// Poprawia kroki zdwojone w całości, w wolnym tempie, gdy nie ma ich z czym
/// porównać.
///
/// Zdradza je tętno. Gdyby 110 kroków na minutę przy 65% tętna maksymalnego
/// było prawdą, wynikałby z tego VO2max wyższy niż u mistrzów, więc kroków
/// było o połowę mniej.
Recording withoutDoubledEasySteps(Recording recording) {
  final steps = recording.valuesOf(Channel.cadence);
  if (steps.isEmpty || !recording.has(Channel.heartRate)) return recording;
  final doubled = _isEasyThroughout(recording)
      ? [(from: 0, to: steps.length)]
      : _easyParts(recording);
  final corrected = [
    for (final (second, value) in steps.indexed)
      value >= _leastDoubled &&
              doubled.any((part) => second >= part.from && second < part.to)
          ? value / 2
          : value,
  ];
  return corrected.indexed.every((entry) {
        final (second, value) = entry;
        return value.isNaN || value == steps[second];
      })
      ? recording
      : recording.withCorrected(Channel.cadence, corrected);
}

typedef _Span = ({int from, int to});

/// Tyle kroków na minutę to już ciężka praca. Mniej zegarek liczy dobrze
/// albo wcale.
const _leastDoubled = 85.0;

/// Zwykła wysokość stopnia; maszyny tylko trochę się różnią.
const _stepMeters = 0.2;

/// Czy przy tętnie [beats] nikt nie zrobiłby tylu kroków: potrzebowałby do
/// tego VO2max od 60 ml/kg/min.
bool _isTooEasy(double steps, double beats, int max) =>
    AerobicCapacity.from((
      climb: steps * _stepMeters,
      beats: beats,
    ), max: max) >=
    60;

/// Czy tętno jest za niskie na te kroki prawie przez cały trening.
bool _isEasyThroughout(Recording recording) {
  final max = recording.zones?.max;
  if (max == null) return false;
  final beats = recording.valuesOf(Channel.heartRate);
  var all = 0, easy = 0;
  for (final (second, steps) in recording.valuesOf(Channel.cadence).indexed) {
    if (steps.isNaN || steps < _leastDoubled || beats[second].isNaN) continue;
    all++;
    if (_isTooEasy(steps, beats[second], max)) easy++;
  }
  return all > 0 && easy * 20 >= all * 19;
}

/// Lżejsze odcinki treningu, np. rozgrzewka przed interwałami.
List<_Span> _easyParts(Recording recording) {
  // Same kroki nie oddzielą rozgrzewki od interwału, skoro są zdwojone.
  final effort = EffortSignal.combined(recording).first;
  final parts = [
    for (final (:from, :to, level: _) in steadySegments(
      RunningSums(effort.values),
      shortest: 60,
    ))
      ?_partFrom(recording, from, to),
  ];
  if (parts.isEmpty) return const [];
  final hardest = parts.reduce((a, b) => b.beats > a.beats ? b : a);
  final max = recording.zones?.max;
  return [
    for (final part in parts)
      if (max != null && _isTooEasy(part.steps, part.beats, max) ||
          // Bez tętna maksymalnego zostaje porównanie z najcięższym odcinkiem:
          // tyle samo kroków nie może dawać tętna niższego o 35 uderzeń.
          part.beats < hardest.beats - 35 && part.steps > 0.9 * hardest.steps)
        (from: part.from, to: part.to),
  ];
}

typedef _Part = ({int from, int to, double steps, double beats});

/// Odcinek od 2 min, w którym zegarek widział kroki, z tętnem z jego końca.
/// Krótszy nie zdąży pokazać, jak był ciężki. Kroki są środkowe z tych, które
/// mogły być zdwojone, a gdy takich nie ma, ze wszystkich.
_Part? _partFrom(Recording recording, int from, int to) {
  final range = (from: Duration(seconds: from), to: Duration(seconds: to));
  if (range.length < const Duration(minutes: 2)) return null;
  final moving = [
    for (final value in recording.measured(Channel.cadence, range))
      if (value > 0) value,
  ];
  if (moving.length * 5 < to - from) return null;
  final fast = [
    for (final value in moving)
      if (value >= _leastDoubled) value,
  ];
  final beats = recording.average(Channel.heartRate, (
    from: Duration(seconds: math.max(from, to - 30)),
    to: range.to,
  ));
  return beats == null
      ? null
      : (
          from: from,
          to: to,
          steps: percentile(fast.isEmpty ? moving : fast, 0.5),
          beats: beats,
        );
}
