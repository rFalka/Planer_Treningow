import 'dart:math' as math;

import '../time_range.dart';
import 'activity.dart';
import 'channel.dart';
import 'recording.dart';
import 'smoothing.dart';

/// Wzniesienia na trasie: przewyższenie, nachylenie i tempo przeliczone na
/// płaski teren.
class Elevation {
  Elevation._(this._recording, this._measured, this._meters);

  /// `null`, gdy zegarek nie mierzył wysokości albo dystansu, a także na
  /// maszynie, gdzie wysokość to tylko wahania ciśnienia.
  static Elevation? of(Recording recording) {
    if (!recording.activity.hasTerrain ||
        !recording.has(Channel.altitude) ||
        !recording.has(Channel.distance)) {
      return null;
    }
    final meters = _withoutGaps(recording.valuesOf(Channel.distance));
    return meters.last - meters.first < _window
        ? null
        : Elevation._(
            recording,
            // Mediana usuwa pojedyncze skoki, np. zanim zegarek złapie
            // satelity.
            medians(_withoutGaps(recording.valuesOf(Channel.altitude)), 11),
            meters,
          );
  }

  final Recording _recording;

  /// Wysokość z zegarka, już bez pojedynczych skoków.
  final List<double> _measured;
  final List<double> _meters;

  late final List<double> _altitude = smoothed(_measured, 11);

  /// Zmiana wysokości w sekundzie [second], bez tego, co w niej zrobiła
  /// pogoda albo winda.
  double climbedAt(int second) =>
      second == 0 ? 0 : _climbed[second] - _climbed[second - 1];

  /// Wysokość bez zmian z pauz i postojów: wtedy rusza się tylko ciśnienie
  /// powietrza albo winda. Od niej zależą podejścia i nachylenie.
  late final List<double> _climbed = () {
    var skipped = 0.0;
    return smoothed([
      for (final (second, value) in _measured.indexed)
        () {
          if (isStanding(second)) {
            skipped += value - _measured[second - 1];
          }
          return value - skipped;
        }(),
    ], 11);
  }();

  /// Czy w tej sekundzie nikt nie szedł: postój albo pauza zegarka.
  bool isStanding(int second) {
    if (second == 0) return false;
    // Pierwsza sekunda po pauzie: wysokość mogła się zmienić bez ruchu.
    if (_recording.valuesOf(Channel.altitude)[second - 1].isNaN) return true;
    double paceOf(List<double> values, int reach) {
      final from = math.max(0, second - reach);
      final to = math.min(values.length - 1, second + reach);
      return (values[to] - values[from]).abs() / (to - from);
    }

    final pace = paceOf(_meters, 5);
    if (pace < _leastMove || pace >= _slowest) return pace < _leastMove;
    return paceOf(_measured, 30) < _slowestClimb ||
        paceOf(_measured, 5) > _lift;
  }

  /// Wolniej niż tyle metrów na sekundę to już postój, chyba że szybko
  /// przybywa wysokości: na stromym szlaku i przy wspinaczce prawie nie
  /// widać ruchu do przodu.
  static const _slowest = 0.2;

  /// 180 m w górę na godzinę. Ciśnienie w pogodzie zmienia się wolniej.
  static const _slowestClimb = 0.05;

  /// Tak szybko w miejscu jedzie się tylko windą.
  static const _lift = 0.5;

  /// Bez żadnego ruchu wysokość zmienia tylko czujnik.
  static const _leastMove = 0.03;

  /// Brakujące sekundy dostają ostatnią znaną wartość.
  static List<double> _withoutGaps(List<double> values) {
    var last = values.firstWhere((value) => !value.isNaN);
    return [for (final value in values) last = value.isNaN ? last : value];
  }

  double get lowest => _altitude.reduce(math.min);
  double get highest => _altitude.reduce(math.max);

  /// Zmiana wysokości, od której liczy się wzniesienie. Mniejsze to zwykle
  /// wahania czujnika.
  static const _threshold = 2.0;

  /// Suma podejść i zejść w metrach.
  late final ({double up, double down}) total = _climbedIn(
    0,
    _altitude.length - 1,
  );

  ({double up, double down}) inRange(TimeRange range) => _climbedIn(
    range.from.inSeconds.clamp(0, _altitude.length - 1),
    range.to.inSeconds.clamp(0, _altitude.length - 1),
  );

  /// Idzie od szczytu do dołka i z powrotem; zawrócenie liczy się dopiero po
  /// [_threshold] metrach.
  ({double up, double down}) _climbedIn(int from, int to) {
    var up = 0.0, down = 0.0;
    var start = _climbed[from], extreme = start;
    var isRising = true;
    for (var second = from; second <= to; second++) {
      final value = _climbed[second];
      if (isRising ? value > extreme : value < extreme) {
        extreme = value;
        continue;
      }
      if ((value - extreme).abs() < _threshold) continue;
      isRising ? up += extreme - start : down += start - extreme;
      isRising = !isRising;
      start = extreme;
      extreme = value;
    }
    isRising ? up += extreme - start : down += start - extreme;
    return (up: up < _threshold ? 0 : up, down: down < _threshold ? 0 : down);
  }

  /// Nachylenie liczy się na takim odcinku; na krótszym decydują błędy
  /// pomiaru.
  static const _window = 100.0;

  /// Nachylenie w każdej sekundzie, np. 0,05 to 5% pod górę.
  late final List<double> grades = () {
    final last = _meters.length - 1;
    var from = 0, to = 0;
    return [
      for (var second = 0; second <= last; second++)
        () {
          while (from < second &&
              _meters[second] - _meters[from] > _window / 2) {
            from++;
          }
          while (to < last && _meters[to] - _meters[second] < _window / 2) {
            to++;
          }
          final distance = _meters[to] - _meters[from];
          return distance < _window / 2
              ? 0.0
              : (_climbed[to] - _climbed[from]) / distance;
        }(),
    ];
  }();

  /// Najbardziej stromy odcinek 100 m w górę i w dół.
  double get steepestUp => grades.reduce(math.max);
  double get steepestDown => grades.reduce(math.min);

  /// Profil trasy: wysokość co [step] metrów.
  List<double> profile({required int step}) {
    final start = _meters.first;
    final count = (_meters.last - start) ~/ step;
    var second = 0;
    return [
      for (var index = 0; index <= count; index++)
        () {
          while (second < _meters.length - 1 &&
              _meters[second] - start < index * step) {
            second++;
          }
          return _altitude[second];
        }(),
    ];
  }

  /// Metr trasy w danej chwili, licząc od jej początku.
  double metersAt(Duration moment) =>
      _meters[moment.inSeconds.clamp(0, _meters.length - 1)] - _meters.first;

  /// Prędkość na płaskim, która kosztuje tyle samo energii co bieg w tym
  /// terenie; `null` poza biegiem i bez pomiaru prędkości.
  ///
  /// Koszt metra biegu zależy od nachylenia według Minettiego i in. (2002).
  double? flatSpeedIn(TimeRange range) {
    if (_recording.activity != Activity.running) return null;
    final speeds = _recording.valuesOf(Channel.speed);
    var sum = 0.0, count = 0;
    for (
      var second = range.from.inSeconds;
      second < math.min(range.to.inSeconds, speeds.length);
      second++
    ) {
      if (speeds[second].isNaN) continue;
      final grade = grades[second].clamp(-_steepestTested, _steepestTested);
      sum += speeds[second] * _costOf(grade) / _costOf(0);
      count++;
    }
    return count == 0 ? null : sum / count;
  }

  /// Dalej Minetti i in. nie mierzyli.
  static const _steepestTested = 0.45;

  /// Energia na metr biegu przy nachyleniu [grade], w J na kilogram.
  static double _costOf(double grade) =>
      ((((155.4 * grade - 30.4) * grade - 43.3) * grade + 46.3) * grade +
              19.5) *
          grade +
      3.6;
}
