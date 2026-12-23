import 'dart:math' as math;

import '../time_range.dart';
import 'channel.dart';
import 'effort_signal.dart';
import 'recording.dart';
import 'smoothing.dart';
import 'steady_segments.dart';

// Na schodach zegarek liczy kroki po wstrząsach i czasem bierze jeden krok za
// dwa. Prawdziwe tempo zdradzają dwie rzeczy: odczyty przeskakujące co chwilę
// między np. 80 i 160 oraz tętno.

/// Poprawia odczyty, obok których jest dużo dwa razy niższych: tempo schodów
/// się nie zmienia, więc prawdziwe są te niższe. `null`, gdy nie ma czego
/// poprawiać.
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
    final half = entry.steps / 2;
    final near = moving.getRange(from, to);
    final lower = near.where((other) => (other.steps - half).abs() < half / 10);
    if (lower.length * 5 >= near.length) halved.add(entry.index);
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

/// Poprawia kroki zdwojone w całości, w wolnym tempie, gdy nie ma ich z czym
/// porównać.
///
/// Zdradza je tętno: 85 kroków na minutę to praca, przy której serce musi
/// bić szybko, więc przy niskim tętnie kroków było o połowę mniej.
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

/// Czy tętno [beats] w chwili [second] jest za niskie na tak szybkie schody:
/// poniżej 78% maksymalnego i trochę więcej w długim treningu, bo wtedy rośnie
/// samo.
bool _isEasy(double beats, int max, int second) =>
    beats < max * (0.78 + 0.025 * second / 3600);

bool _isEasyThroughout(Recording recording) {
  final max = recording.zones?.max;
  if (max == null) return false;
  final beats = recording.valuesOf(Channel.heartRate);
  var hard = 0;
  for (final (second, value) in beats.indexed) {
    if (!value.isNaN && !_isEasy(value, max, second)) hard++;
  }
  return hard * 20 < beats.length;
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
      if (max != null && _isEasy(part.beats, max, part.to) ||
          // Bez tętna maksymalnego zostaje porównanie z najcięższym odcinkiem:
          // tyle samo kroków nie może dawać tętna niższego o 35 uderzeń.
          part.beats < hardest.beats - 35 && part.steps > 0.9 * hardest.steps)
        (from: part.from, to: part.to),
  ];
}

typedef _Part = ({int from, int to, double steps, double beats});

/// Odcinek od 2 min, w którym zegarek widział kroki, z tętnem z jego końca.
/// Krótszy nie zdąży pokazać, jak był ciężki.
_Part? _partFrom(Recording recording, int from, int to) {
  final range = (from: Duration(seconds: from), to: Duration(seconds: to));
  if (range.length < const Duration(minutes: 2)) return null;
  final moving = [
    for (final value in recording.measured(Channel.cadence, range))
      if (value > 0) value,
  ];
  if (moving.length * 5 < to - from) return null;
  final beats = recording.average(Channel.heartRate, (
    from: Duration(seconds: math.max(from, to - 30)),
    to: range.to,
  ));
  return beats == null
      ? null
      : (from: from, to: to, steps: percentile(moving, 0.5), beats: beats);
}
