import 'errors.dart';
import 'language.dart';

/// Jeden pomiar z zegarka: chwila i uderzenia na minutę.
typedef HeartRateSample = ({DateTime time, int beats});

/// Tętno we fragmencie wykresu; `change` to różnica między końcem
/// a początkiem.
typedef HeartRateRange = ({
  double average,
  int highest,
  int lowest,
  int change,
});

/// Przebieg tętna z zegarka: jedna wartość na każdą sekundę od [start].
///
/// Zegarki zapisują pomiar co sekundę albo rzadziej, gdy tętno się nie
/// zmienia. Krótkie przerwy wypełnia prosta między sąsiednimi pomiarami,
/// a dłuższe zostają puste, żeby średnia nie liczyła się z czegoś, czego nie
/// zmierzono.
class HeartRateTrack {
  HeartRateTrack({
    required this.start,
    required List<int> beats,
    required this.addedAt,
  }) : beats = List.unmodifiable(beats) {
    if (beats.every((value) => value == missing)) {
      throw ValidationException(
        tr(
          'W tym pliku nie ma pomiaru tętna.',
          'There is no heart rate in this file.',
        ),
      );
    }
    if (beats.any((value) => value != missing && !_isPlausible(value))) {
      throw ValidationException(
        tr('Zapis tętna jest uszkodzony.', 'The heart rate data is damaged.'),
      );
    }
  }

  /// Układa [samples] w równe sekundy. Kolejność nie ma znaczenia,
  /// a wartości, których serce nie osiąga, są pomijane.
  factory HeartRateTrack.fromSamples(
    Iterable<HeartRateSample> samples, {
    required DateTime addedAt,
  }) {
    final sorted = [
      for (final sample in samples)
        if (_isPlausible(sample.beats)) sample,
    ]..sort((a, b) => a.time.compareTo(b.time));
    if (sorted.isEmpty) {
      return HeartRateTrack(start: addedAt, beats: const [], addedAt: addedAt);
    }
    final start = sorted.first.time;
    if (sorted.last.time.difference(start) > _longest) {
      throw ValidationException(
        tr(
          'Ten plik obejmuje więcej niż dobę. Wybierz plik z jednego '
              'treningu.',
          'This file covers more than a day. Choose a file with one workout.',
        ),
      );
    }
    final beats = <int>[];
    HeartRateSample? previous;
    for (final sample in sorted) {
      final second = sample.time.difference(start).inSeconds;
      if (previous case final known?) {
        final from = known.time.difference(start).inSeconds;
        final gap = second - from;
        // Dwa pomiary w jednej sekundzie: zostaje pierwszy.
        if (gap == 0) continue;
        for (var step = 1; step < gap; step++) {
          beats.add(
            gap > _longestGap.inSeconds
                ? missing
                : filledBetween(known.beats, sample.beats, step / gap),
          );
        }
      }
      beats.add(sample.beats);
      previous = sample;
    }
    return HeartRateTrack(start: start, beats: beats, addedAt: addedAt);
  }

  /// Sekunda bez pomiaru.
  static const missing = 0;

  /// Najdłuższa przerwa między pomiarami, którą jeszcze się wypełnia.
  static const _longestGap = Duration(seconds: 15);
  static const _longest = Duration(days: 1);

  static bool _isPlausible(int beats) => beats >= 25 && beats <= 250;

  /// Tętno w przerwie między pomiarami [from] i [to], w części [share] drogi.
  ///
  /// Połówki zostają przy wcześniejszym pomiarze, więc raz idą w górę, a raz
  /// w dół. Gdy zegarek zapisuje co drugą sekundę, są ich setki
  /// i zaokrąglane zawsze w górę zawyżałyby średnią.
  static int filledBetween(num from, num to, double share) {
    final value = from + (to - from) * share;
    return to > from ? (value - 0.5).ceil() : (value + 0.5).floor();
  }

  final DateTime start;

  /// Uderzenia na minutę w kolejnych sekundach; [missing] tam, gdzie zegarek
  /// nic nie zapisał.
  final List<int> beats;

  /// Kiedy dołączono plik. Trener dostaje wtedy trening jeszcze raz, już
  /// z tętnem.
  final DateTime addedAt;

  DateTime get end => start.add(Duration(seconds: beats.length));

  /// Zmierzone wartości od [from] do [to], bez tej ostatniej sekundy.
  Iterable<int> between(DateTime from, DateTime to) {
    final first = _indexOf(from).clamp(0, beats.length);
    final last = _indexOf(to).clamp(first, beats.length);
    return beats.getRange(first, last).where((value) => value != missing);
  }

  /// Każda sekunda od [from] do [to], także te spoza zapisu: jako [missing].
  List<int> secondsBetween(DateTime from, DateTime to) => [
    for (var index = _indexOf(from); index < _indexOf(to); index++)
      index >= 0 && index < beats.length ? beats[index] : missing,
  ];

  /// Fragment od [from] do [to]; `null`, gdy zegarek nic wtedy nie zmierzył.
  HeartRateTrack? cut(DateTime from, DateTime to) {
    final first = _indexOf(from).clamp(0, beats.length);
    final last = _indexOf(to).clamp(first, beats.length);
    final part = beats.sublist(first, last);
    return part.every((value) => value == missing)
        ? null
        : HeartRateTrack(
            start: start.add(Duration(seconds: first)),
            beats: part,
            addedAt: addedAt,
          );
  }

  /// Fragment z czasu protokołu od [from] do [to], z zapasem na tętno tuż
  /// przed nim i spadek po ostatnim odcinku; `null`, gdy w samym protokole
  /// zegarek nic nie zmierzył.
  HeartRateTrack? cutAround(DateTime from, DateTime to) =>
      between(from, to).isEmpty
      ? null
      : cut(from.subtract(_before), to.add(_after));

  static const _before = Duration(minutes: 1);
  static const _after = Duration(minutes: 3);

  /// Ten sam zapis dołączony w chwili [addedAt].
  HeartRateTrack addedOn(DateTime addedAt) =>
      HeartRateTrack(start: start, beats: beats, addedAt: addedAt);

  /// Ten zapis uzupełniony o [other], np. gdy dwa protokoły jednego treningu
  /// są w dwóch plikach. Tam, gdzie mierzyły oba, zostaje ten nowszy.
  HeartRateTrack joined(HeartRateTrack other) {
    final from = start.isBefore(other.start) ? start : other.start;
    final to = end.isAfter(other.end) ? end : other.end;
    final newest = other.addedAt.isBefore(addedAt) ? this : other;
    final older = identical(newest, other) ? this : other;
    final beats = newest.secondsBetween(from, to);
    for (final (index, value) in older.secondsBetween(from, to).indexed) {
      if (beats[index] == missing) beats[index] = value;
    }
    return HeartRateTrack(start: from, beats: beats, addedAt: newest.addedAt);
  }

  int _indexOf(DateTime time) =>
      (time.difference(start).inMilliseconds / 1000).floor();

  @override
  bool operator ==(Object other) =>
      other is HeartRateTrack &&
      other.start.isAtSameMomentAs(start) &&
      other.addedAt.isAtSameMomentAs(addedAt) &&
      other.beats.length == beats.length &&
      other.beats.indexed.every((entry) => beats[entry.$1] == entry.$2);

  @override
  int get hashCode => Object.hash(
    start.millisecondsSinceEpoch,
    addedAt.millisecondsSinceEpoch,
    beats.length,
  );
}
