import 'dart:math' as math;

import 'activity.dart';
import 'channel.dart';
import 'recording.dart';
import 'smoothing.dart';

/// Jak ciężka była praca w kolejnych sekundach: od 0, gdy było najlżej, do
/// 1, gdy najmocniej.
///
/// Prędkość, moc i kroki zmieniają się od razu, ale nie zawsze mówią o
/// wysiłku, np. pod górę. Tętno mówi o nim zawsze, tyle że z opóźnieniem.
/// Dlatego sygnał łączy jedno z drugim, a z tętna liczy najpierw poziom, do
/// którego ono zmierza.
class EffortSignal {
  EffortSignal._(
    this.values, {
    required this.hasOutput,
    this._beats = const [],
  });

  final List<double> values;

  /// Tętno bez przerw w pomiarze; puste, gdy go nie ma w sygnale.
  final List<double> _beats;

  /// Czy oprócz tętna jest w nim praca. Bez niej granice odcinków są
  /// przybliżone.
  final bool hasOutput;

  /// Kanał, który mówi o wykonanej pracy; `null`, gdy zegarek mierzył samo
  /// tętno.
  static Channel? outputOf(Recording recording) => [
    // Na basenie zegarek mierzy tylko pojedyncze długości.
    if (recording.activity != Activity.swimming) ...[
      Channel.power,
      Channel.speed,
    ],
    if (recording.activity.isPacedByCadence) Channel.cadence,
  ].where(recording.has).firstOrNull;

  /// Sygnały z pracy i tętna razem, dla kilku szybkości reakcji serca.
  static List<EffortSignal> combined(Recording recording) =>
      _build(outputOf(recording), recording, withHeartRate: true);

  /// Sygnały z samego kanału [channel].
  static List<EffortSignal> from(Channel channel, Recording recording) =>
      channel == Channel.heartRate
      ? _build(null, recording, withHeartRate: true)
      : _build(channel, recording, withHeartRate: false);

  /// Po ilu sekundach tętno pokonuje ok. 63% drogi do nowego poziomu. Różni
  /// się między ludźmi, więc sprawdza się kilka wartości.
  static const _reactions = [40, 60, 80];

  static List<EffortSignal> _build(
    Channel? output,
    Recording recording, {
    required bool withHeartRate,
  }) {
    final values = output == null
        ? const <double>[]
        : recording.valuesOf(output);
    final work = values.isEmpty
        ? null
        : _scaled([
            for (final value in values) value.isNaN ? 0 : value,
          ], least: _leastWork);
    if (!withHeartRate || !recording.has(Channel.heartRate)) {
      return [if (work != null) EffortSignal._(work, hasOutput: true)];
    }
    final beats = _filled(recording.valuesOf(Channel.heartRate));
    final level = smoothed(beats, 9);
    final change = slopes(beats, -10, 10);
    return [
      for (final reaction in _reactions)
        if (_scaled([
              for (var second = 0; second < level.length; second++)
                level[second] + reaction * change[second],
            ], least: _leastBeats)
            case final heart)
          EffortSignal._(
            [
              for (var second = 0; second < heart.length; second++)
                // W pauzie zegarka nie wiadomo, czy ktoś dalej pracował; mówi
                // o tym dopiero tętno.
                work == null || values[second].isNaN
                    ? heart[second]
                    : (heart[second] + work[second]) / 2,
            ],
            hasOutput: work != null,
            beats: beats,
          ),
    ];
  }

  /// Tętno bez drobnych wahań, do szukania granic odcinków.
  List<double> get steadyBeats => smoothed(_beats, 9);

  /// Tętno z przerwami wypełnionymi prostą; na brzegach powtarza się
  /// najbliższy pomiar.
  static List<double> _filled(List<double> values) {
    final filled = [...values];
    int? last;
    for (var index = 0; index <= values.length; index++) {
      if (index < values.length && values[index].isNaN) continue;
      final from = last == null
          ? (index < values.length ? values[index] : 0.0)
          : values[last];
      final to = index < values.length ? values[index] : from;
      final start = last ?? -1;
      for (var gap = start + 1; gap < index; gap++) {
        filled[gap] = from + (to - from) * (gap - start) / (index - start);
      }
      last = index;
    }
    return filled;
  }

  /// Przelicza wartości tak, żeby 0 i 1 były blisko najniższej i najwyższej,
  /// ale bez pojedynczych skoków. Rozpiętość jest nie mniejsza niż [least],
  /// bo inaczej drobne wahania równego treningu wyglądałyby jak interwały.
  static List<double> _scaled(
    List<double> values, {
    required double Function(double top) least,
  }) {
    final smooth = smoothed(values, 5);
    final low = percentile(smooth, 0.05);
    final top = percentile(smooth, 0.95);
    final range = math.max(top - low, least(top));
    return [
      for (final value in smooth)
        range <= 0 ? 0 : ((value - low) / range).clamp(-0.25, 1.25),
    ];
  }

  /// Praca różni się w interwałach co najmniej o jedną czwartą, a tętno
  /// o 20 uderzeń.
  static double _leastWork(double top) => top / 4;
  static double _leastBeats(double top) => 20;
}
