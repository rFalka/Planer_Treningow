import 'dart:math' as math;

import '../heart_rate_zones.dart';
import '../time_range.dart';
import 'channel.dart';
import 'recording.dart';
import 'smoothing.dart';

/// Powód, dla którego tętno z pliku trzeba czytać ostrożnie.
sealed class HeartRateDoubt {
  const HeartRateDoubt();

  /// Wszystko, co budzi wątpliwości w [recording]; pusta lista, gdy pomiar
  /// wygląda dobrze.
  static List<HeartRateDoubt> of(Recording recording, {HeartRateZones? zones}) {
    if (!recording.has(Channel.heartRate)) return const [];
    final sensors = SensorsDisagree.of(recording);
    final rhythm = StepRhythm.of(recording);
    return [
      ?sensors,
      ?rhythm,
      // Tamte mówią już, skąd wziął się skok.
      if (sensors == null && rhythm == null) ?LevelJump.of(recording),
      ?BeatsMissing.of(recording),
      ?AboveMaximum.of(recording, zones),
    ];
  }
}

/// Zegarek zapisał tętno z dwóch czujników, z pasa i z nadgarstka, a one się
/// nie zgadzają. Jeden musi się mylić.
class SensorsDisagree extends HeartRateDoubt {
  const SensorsDisagree._(this.difference, this.share);

  static SensorsDisagree? of(Recording recording) {
    if (!recording.has(Channel.wristHeartRate)) return null;
    // Na nadgarstku tętno pojawia się kilka sekund później, więc porównuje się
    // średnie z pół minuty.
    final used = recording.smoothedOf(Channel.heartRate, 30);
    final wrist = recording.smoothedOf(Channel.wristHeartRate, 30);
    var sum = 0.0;
    var count = 0, different = 0;
    for (final (second, beats) in used.indexed) {
      final other = wrist[second];
      if (beats.isNaN || other.isNaN) continue;
      final gap = (beats - other).abs();
      sum += gap;
      count++;
      if (gap > _large) different++;
    }
    return different < _shortest || different < count * _leastShare
        ? null
        : SensorsDisagree._(sum / count, different / count);
  }

  /// Taka różnica nie jest już zwykłym opóźnieniem czujnika.
  static const _large = 10;

  /// Tyle sekund i taka część zapisu wystarczy, żeby o tym powiedzieć.
  /// W treningach ze sprawnym pasem było to najwyżej 1,6% czasu.
  static const _shortest = 60;
  static const _leastShare = 0.05;

  /// Średnia różnica w uderzeniach.
  final double difference;

  /// Jaką część czasu różnica była duża, od 0 do 1.
  final double share;
}

/// Tętno nagle przeskoczyło na tempo kroków i przy nim zostało.
///
/// Czujnik na nadgarstku widzi krew poruszaną krokami i potrafi wziąć ją za
/// puls. Sama równość jeszcze nic nie znaczy, bo przy szybkim biegu tętno
/// i kadencja często są podobne; zdradza dopiero skok.
class StepRhythm extends HeartRateDoubt {
  const StepRhythm._(this.range, this.beats);

  static StepRhythm? of(Recording recording) {
    if (!recording.activity.hasSteps || !recording.has(Channel.cadence)) {
      return null;
    }
    final beats = recording.valuesOf(Channel.heartRate);
    final steps = recording.smoothedOf(Channel.cadence, 15);
    TimeRange? longest;
    int? from;
    for (var second = 0; second <= beats.length; second++) {
      final isLocked =
          second < beats.length && (beats[second] - steps[second]).abs() <= 3;
      if (isLocked) {
        from ??= second;
        continue;
      }
      if (from case final start? when second - start >= _shortest) {
        if ((_jumpsAt(beats, start) || _jumpsAt(beats, second)) &&
            second - start > (longest?.length.inSeconds ?? 0)) {
          longest = (
            from: Duration(seconds: start),
            to: Duration(seconds: second),
          );
        }
      }
      from = null;
    }
    return longest == null
        ? null
        : StepRhythm._(
            longest,
            recording.average(Channel.heartRate, longest)!.round(),
          );
  }

  static const _shortest = 120;

  /// Czy wokół [second] tętno zmieniło się o 15 uderzeń w 10 s. Serce tego nie
  /// robi.
  static bool _jumpsAt(List<double> beats, int second) {
    for (
      var time = math.max(0, second - 10);
      time + 10 < math.min(beats.length, second + 20);
      time++
    ) {
      if ((beats[time + 10] - beats[time]).abs() >= 15) return true;
    }
    return false;
  }

  /// Najdłuższy taki fragment.
  final TimeRange range;

  /// Tempo, na którym zatrzymało się tętno.
  final int beats;
}

/// Tętno w kilka sekund zmieniło poziom i przy nowym zostało.
///
/// Tak wygląda czujnik na nadgarstku, który przez pierwsze minuty nie widział
/// dobrze pulsu i nagle go złapał. Po jednej stronie skoku pomiar jest zły,
/// a gdy tętno skoczyło w górę, to po tej wcześniejszej.
class LevelJump extends HeartRateDoubt {
  const LevelJump._(this.moment, this.from, this.to, this.count);

  static LevelJump? of(Recording recording) {
    final beats = recording.valuesOf(Channel.heartRate);
    final jumps = <({int second, double from, double to})>[];
    for (
      var second = _start;
      second + _time + _around <= beats.length;
      second++
    ) {
      final change = beats[second + _time] - beats[second];
      if (change.isNaN || change.abs() < _jump) continue;
      final from = _levelFrom(beats, second - _around);
      final to = _levelFrom(beats, second + _time);
      if (from == null || to == null || (to - from) * change.sign < _level) {
        continue;
      }
      jumps.add((second: second, from: from, to: to));
      // Ten sam skok widać też w kolejnych sekundach.
      second += _around;
    }
    if (jumps.isEmpty) return null;
    final (:second, :from, :to) = jumps.reduce(
      (a, b) => (b.to - b.from).abs() > (a.to - a.from).abs() ? b : a,
    );
    return LevelJump._(
      Duration(seconds: second),
      from.round(),
      to.round(),
      jumps.length,
    );
  }

  /// Środkowe tętno z [_around] sekund od [start]; `null`, gdy brakuje w nich
  /// pomiaru.
  static double? _levelFrom(List<double> beats, int start) {
    final part = beats.sublist(start, start + _around)..sort();
    return part.any((value) => value.isNaN) ? null : part[_around ~/ 2];
  }

  /// Tyle uderzeń w tyle sekund. W treningach ze sprawnym pasem było to
  /// najwyżej 18.
  static const _jump = 25;
  static const _time = 5;

  /// O tyle muszą się różnić poziomy z pół minuty przed skokiem i po nim.
  /// Bez tego to pojedynczy skok, który zaraz wraca.
  static const _level = 20;
  static const _around = 30;

  /// Na samym początku czujnik dopiero szuka pulsu, a te 2 min nie zmieniają
  /// ani średniej, ani stref.
  static const _start = 120;

  /// Kiedy był największy skok.
  final Duration moment;

  /// Tętno przed nim i po nim.
  final int from;
  final int to;

  /// Ile było takich skoków.
  final int count;

  bool get isUp => to > from;
}

/// Zegarek nie zmierzył tętna przez część treningu, chociaż nie był
/// zatrzymany.
class BeatsMissing extends HeartRateDoubt {
  const BeatsMissing._(this.share);

  static BeatsMissing? of(Recording recording) {
    final active = recording.seconds - recording.pausesIn().inSeconds;
    final measured = recording
        .measured(Channel.heartRate, recording.whole)
        .length;
    final share = active == 0 ? 0.0 : 1 - measured / active;
    return share < _leastShare ? null : BeatsMissing._(share);
  }

  static const _leastShare = 0.05;

  /// Jakiej części czasu bez pauz brakuje, od 0 do 1.
  final double share;
}

/// Tętno było wyższe niż ustawione maksymalne, więc strefy są za nisko.
class AboveMaximum extends HeartRateDoubt {
  const AboveMaximum._(this.reached, this.maximum);

  static AboveMaximum? of(Recording recording, HeartRateZones? zones) {
    if (zones == null) return null;
    // Średnia z 5 s, żeby nie decydował pojedynczy pomiar.
    final highest = smoothed([
      for (final value in recording.valuesOf(Channel.heartRate))
        value.isNaN ? 0 : value,
    ], 5).reduce(math.max).round();
    return highest > zones.max ? AboveMaximum._(highest, zones.max) : null;
  }

  final int reached;
  final int maximum;
}
