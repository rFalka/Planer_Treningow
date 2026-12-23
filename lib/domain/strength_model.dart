import 'dart:math' as math;

import 'language.dart';
import 'progress.dart';
import 'set_result.dart';

/// Skąd model wie, ile powtórzeń zostało w zapasie.
enum ReserveSource {
  /// Seria do upadku (AMRAP): RIR 0 bez szacowania.
  exact,

  /// Użytkownik wpisał RIR.
  reported,

  /// RIR nie wpisano, więc model bierze RIR z planu.
  planned,

  /// Ani wpisu, ani planu: model zakłada serię do upadku.
  unknown,
}

/// Seria, która reprezentuje jeden trening ćwiczenia: ta z najwyższym
/// szacunkiem wzorem Epleya.
class StrengthSample {
  const StrengthSample({
    required this.date,
    required this.loadKg,
    required this.reps,
    this.reportedReserve,
    this.plannedReserve,
    this.toFailure = false,
  });

  final DateTime date;

  /// Podniesiony ciężar; w ćwiczeniu z masą ciała masa ciała z obciążeniem.
  final double loadKg;
  final int reps;

  /// RIR wpisany przy serii.
  final int? reportedReserve;

  /// RIR z planu dla tej serii.
  final int? plannedReserve;

  /// Seria do upadku (AMRAP).
  final bool toFailure;

  ReserveSource get source => toFailure
      ? ReserveSource.exact
      : reportedReserve != null
      ? ReserveSource.reported
      : plannedReserve != null
      ? ReserveSource.planned
      : ReserveSource.unknown;

  /// Powtórzenia plus wpisany RIR, czyli liczba, którą widzi użytkownik.
  int get reportedToFailure => reps + (reportedReserve ?? 0);

  /// Reprezentatywna seria treningu; `null`, gdy nie było zwykłej serii
  /// powtórzeń ze znanym ciężarem. Seria do upadku ma pierwszeństwo, bo jej
  /// wynik nie zależy od szacowania zapasu.
  static StrengthSample? of(ExerciseEntry entry) {
    if (!entry.countsForOneRepMax) return null;
    StrengthSample? best;
    double? bestEstimate;
    final log = entry.log;
    final onlyToFailure = log.results.any((result) => result.toFailure);
    for (final (index, result) in log.results.indexed) {
      if (onlyToFailure && !result.toFailure) continue;
      final load = entry.loadOf(result);
      if (load == null ||
          load <= 0 ||
          result.measure != Measure.reps ||
          result.value < 1) {
        continue;
      }
      final estimate = estimateOneRepMax(
        load,
        result.value,
        reserve: result.reserve ?? 0,
      );
      if (bestEstimate == null || estimate > bestEstimate) {
        bestEstimate = estimate;
        best = StrengthSample(
          date: entry.date,
          loadKg: load,
          reps: result.value,
          reportedReserve: result.reserve,
          plannedReserve: log.exercise?.reserveForSet(log.setNumber(index) - 1),
          toFailure: result.toFailure,
        );
      }
    }
    return best;
  }

  /// Reprezentatywne serie z historii ćwiczenia, od najstarszego treningu.
  ///
  /// Bez treningów z ulgą po przerwie: ciężar jest wtedy daleko od granicy,
  /// a duży zapas trudno ocenić, więc szacunek 1RM wychodziłby zaniżony.
  static List<StrengthSample> fromSummary(ExerciseSummary summary) => [
    for (final entry in summary.entries.reversed)
      if (!entry.log.isRelieved) ?of(entry),
  ];
}

/// Szacowany 1RM po jednym treningu.
class OneRepMaxEstimate {
  const OneRepMaxEstimate({
    required this.date,
    required this.kilograms,
    this.lowKg,
    this.highKg,
  });

  final DateTime date;
  final double kilograms;

  /// Granice przedziału 80%; `null` w modelu klasycznym.
  final double? lowKg;
  final double? highKg;

  bool get hasRange => lowKg != null && highKg != null;
}

/// Siła w ćwiczeniu w danym dniu według modelu: 1RM i krzywa powtórzeń
/// 1RM = ciężar × (1 + (powt. + RIR + poprawka − przesunięcie) / k).
class StrengthState {
  const StrengthState({
    required this.oneRepMaxKg,
    required this.k,
    this.reserveCorrection = 0,
    this.offset = 1,
  });

  final double oneRepMaxKg;
  final double k;

  /// Powtórzenia doliczane do wpisanego RIR.
  final double reserveCorrection;

  /// 1 w modelu eksperymentalnym (1 powtórzenie to sam 1RM), 0 we wzorze
  /// Epleya.
  final double offset;

  /// Ciężar, przy którym wyjdzie [reps] powtórzeń z wpisanym RIR [reserve].
  double loadFor(int reps, int reserve) =>
      oneRepMaxKg / (1 + (reps + reserve + reserveCorrection - offset) / k);

  /// Ile powtórzeń razem z wpisanym RIR wyjdzie przy [loadKg].
  double reportedRepsAt(double loadKg) =>
      offset + k * (oneRepMaxKg / loadKg - 1) - reserveCorrection;

  /// Ile powtórzeń do upadku naprawdę wyjdzie przy [loadKg].
  double repsToFailureAt(double loadKg) =>
      offset + k * (oneRepMaxKg / loadKg - 1);

  /// Największy ciężar na [reps] powtórzeń do upadku, np. 5RM.
  double loadToFailure(int reps) => oneRepMaxKg / (1 + (reps - offset) / k);

  /// Ten sam kształt krzywej przy innym 1RM.
  StrengthState withOneRepMax(double kilograms) => StrengthState(
    oneRepMaxKg: kilograms,
    k: k,
    reserveCorrection: reserveCorrection,
    offset: offset,
  );

  /// Przewidywany wynik [sample] w tej samej postaci co zapis: powtórzenia
  /// z wpisanym RIR, a w serii do upadku same powtórzenia.
  double repsAt(StrengthSample sample) => sample.toFailure
      ? repsToFailureAt(sample.loadKg)
      : reportedRepsAt(sample.loadKg);

  /// Siła z jednej serii: [loadKg] na [reps] powtórzeń przy RIR [reserve]
  /// (`null` w serii do upadku), z krzywą i poprawką z [curve].
  factory StrengthState.fromSet(
    double loadKg,
    int reps, {
    required int? reserve,
    required StrengthState curve,
  }) {
    final toFailure =
        reps +
        (reserve == null ? 0 : reserve + curve.reserveCorrection) -
        curve.offset;
    return StrengthState(
      oneRepMaxKg: loadKg * (1 + toFailure / curve.k),
      k: curve.k,
      reserveCorrection: curve.reserveCorrection,
      offset: curve.offset,
    );
  }
}

/// Sposób szacowania 1RM z historii ćwiczenia.
abstract interface class OneRepMaxModel {
  /// Szacunek po każdym treningu, od najstarszego.
  List<OneRepMaxEstimate> estimates(List<StrengthSample> samples);

  /// Siła w dniu [date] na podstawie treningów [samples] sprzed tego dnia;
  /// `null` bez treningów.
  StrengthState? stateAt(List<StrengthSample> samples, DateTime date);
}

/// Wzór Epleya z wpisanym RIR, z najlepszej serii treningu.
class ClassicModel implements OneRepMaxModel {
  const ClassicModel();

  static double _estimate(StrengthSample sample) => estimateOneRepMax(
    sample.loadKg,
    sample.reps,
    reserve: sample.reportedReserve ?? 0,
  );

  @override
  List<OneRepMaxEstimate> estimates(List<StrengthSample> samples) => [
    for (final sample in samples)
      OneRepMaxEstimate(date: sample.date, kilograms: _estimate(sample)),
  ];

  /// Szacunek z ostatniego treningu i krzywa Epleya.
  @override
  StrengthState? stateAt(List<StrengthSample> samples, DateTime date) =>
      samples.isEmpty
      ? null
      : StrengthState(oneRepMaxKg: _estimate(samples.last), k: 30, offset: 0);
}

/// Jak bardzo można ufać szacunkowi eksperymentalnemu.
enum EstimateQuality {
  heavy(
    'Szacunek z ciężkich serii, do ok. 8 powtórzeń.',
    'Estimate from heavy sets, up to about 8 reps.',
  ),
  moderate(
    'Szacunek z serii do ok. 12 powtórzeń.',
    'Estimate from sets of up to about 12 reps.',
  ),
  light(
    'Ostatnio tylko serie ponad 12 powtórzeń, szacunek orientacyjny.',
    'Only sets above 12 reps lately, so this is a rough estimate.',
  );

  const EstimateQuality(this._polish, this._english);

  final String _polish;
  final String _english;

  String get description => tr(_polish, _english);
}

/// Osobista krzywa ćwiczenia: o ile mniej powtórzeń przy większym ciężarze.
class StrengthCurve {
  const StrengthCurve({
    required this.k,
    required this.kSd,
    required this.pairs,
  });

  /// Współczynnik k ze wzoru 1RM = ciężar × (1 + (powt. − 1) / k).
  final double k;

  /// Niepewność k (odchylenie standardowe).
  final double kSd;

  /// Ile par treningów o różnych ciężarach posłużyło do wyliczenia k.
  final int pairs;

  /// Czy k pochodzi z danych, a nie tylko z wartości startowej.
  bool get isPersonal => pairs > 0;
}

/// Wynik modelu eksperymentalnego dla jednego ćwiczenia.
class StrengthAnalysis {
  const StrengthAnalysis({
    required this.estimates,
    required this.curve,
    required this.quality,
  });

  final List<OneRepMaxEstimate> estimates;
  final StrengthCurve curve;
  final EstimateQuality quality;

  OneRepMaxEstimate get latest => estimates.last;
}

/// Model eksperymentalny: osobista krzywa powtórzeń i śledzenie siły
/// w czasie prostym filtrem Kalmana, z przedziałem 80%.
///
/// Uzasadnienie liczb jest w dokumencie „Model 1RM i asystent progresji”:
/// k startowe 36 (SD 10) z metaanalizy Nuzzo 2024, wahania z dnia na dzień
/// ok. 3,5% (Grgic 2020), poprawka RIR +1 (Halperin 2022).
class ExperimentalModel implements OneRepMaxModel {
  const ExperimentalModel({this.reserveCorrection = 1.0});

  /// Ile powtórzeń dolicza się do wpisanego lub planowanego RIR.
  final double reserveCorrection;

  static const startK = 36.0;
  static const startKSd = 10.0;
  static const _dayToDay = 0.035;
  static const _levelNoise = 0.002;
  static const _slopeNoise = 0.0004;
  static const _slopeMemoryDays = 28.0;
  static const _pairMaxDays = 10;
  static const _pairMinLoadRatio = 0.05;
  static const _correctionSd = 1.0;
  static const _z80 = 1.2816;

  /// Powtórzenia do upadku w oczach modelu i niepewność tej liczby.
  ({double reps, double sd}) _toFailure(StrengthSample sample) =>
      switch (sample.source) {
        ReserveSource.exact => (reps: sample.reps.toDouble(), sd: 0.3),
        ReserveSource.reported => (
          reps: sample.reps + sample.reportedReserve! + reserveCorrection,
          sd: 0.5 + 0.4 * sample.reportedReserve!,
        ),
        ReserveSource.planned => (
          reps: sample.reps + sample.plannedReserve! + reserveCorrection,
          sd: 1.0 + 0.4 * sample.plannedReserve!,
        ),
        ReserveSource.unknown => (reps: sample.reps.toDouble(), sd: 1.5),
      };

  /// k z par treningów w odstępie do 10 dni, w których ciężar różnił się
  /// o co najmniej 5%. Bez takich par zostaje wartość startowa.
  StrengthCurve curveOf(List<StrengthSample> samples) {
    var precision = 1 / (startKSd * startKSd);
    var sum = startK * precision;
    var pairs = 0;
    for (var i = 0; i < samples.length; i++) {
      for (var j = i + 1; j < samples.length; j++) {
        final a = samples[i];
        final b = samples[j];
        if (b.date.difference(a.date).inDays > _pairMaxDays) break;
        if ((math.log(a.loadKg / b.loadKg)).abs() < _pairMinLoadRatio) {
          continue;
        }
        final na = _toFailure(a);
        final nb = _toFailure(b);
        final loadShare = 1 - a.loadKg / b.loadKg;
        final k = (na.reps - nb.reps) / loadShare - (na.reps - 1);
        double variance(({double reps, double sd}) n) =>
            n.sd * n.sd +
            math.pow(_dayToDay * (startK + n.reps - 1), 2).toDouble();
        // Razy dwa, bo sąsiednie pary dzielą treningi.
        final pairVariance =
            2 *
            ((variance(na) + variance(nb)) / (loadShare * loadShare) +
                variance(na));
        precision += 1 / pairVariance;
        sum += k / pairVariance;
        pairs++;
      }
    }
    return StrengthCurve(
      k: (sum / precision).clamp(8.0, 150.0),
      kSd: 1 / math.sqrt(precision),
      pairs: pairs,
    );
  }

  @override
  List<OneRepMaxEstimate> estimates(List<StrengthSample> samples) =>
      analyze(samples)?.estimates ?? const [];

  /// Szacunki z przedziałami, krzywa i jakość; `null` bez treningów.
  StrengthAnalysis? analyze(List<StrengthSample> samples) {
    if (samples.isEmpty) return null;
    final curve = curveOf(samples);
    final filter = _Filter(this, curve.k);
    final estimates = <OneRepMaxEstimate>[];
    for (final sample in samples) {
      filter.add(sample);
      final n = _toFailure(sample).reps;
      final spread = _z80 * math.sqrt(filter.levelVariance + _extra(curve, n));
      estimates.add(
        OneRepMaxEstimate(
          date: sample.date,
          kilograms: math.exp(filter.level),
          lowKg: math.exp(filter.level - spread),
          highKg: math.exp(filter.level + spread),
        ),
      );
    }
    return StrengthAnalysis(
      estimates: estimates,
      curve: curve,
      quality: _qualityOf(samples),
    );
  }

  /// Niepewność wspólna dla wszystkich treningów: k i poprawka RIR.
  double _extra(StrengthCurve curve, double reps) {
    final u = 1 / curve.k;
    final uSd = curve.kSd / (curve.k * curve.k);
    final slopeU = (reps - 1) / (1 + (reps - 1) * u);
    final fromK = slopeU * uSd;
    final fromCorrection = _correctionSd / (curve.k + reps - 1);
    return fromK * fromK + fromCorrection * fromCorrection;
  }

  EstimateQuality _qualityOf(List<StrengthSample> samples) {
    final recent = [
      for (final sample in samples.skip(math.max(0, samples.length - 4)))
        _toFailure(sample).reps,
    ]..sort();
    final median = recent[recent.length ~/ 2];
    if (median <= 8.5) return EstimateQuality.heavy;
    if (median <= 12.5) return EstimateQuality.moderate;
    return EstimateQuality.light;
  }

  @override
  StrengthState? stateAt(List<StrengthSample> samples, DateTime date) {
    if (samples.isEmpty) return null;
    final k = curveOf(samples).k;
    final filter = _Filter(this, k);
    samples.forEach(filter.add);
    return StrengthState(
      oneRepMaxKg: math.exp(filter.levelAt(date)),
      k: k,
      reserveCorrection: reserveCorrection,
    );
  }

  /// Prognoza 1RM na [date], np. dzień testu, z przedziałem 80% i zmianą
  /// szacunku w ostatnich tygodniach; `null` bez treningów.
  ///
  /// Tempo zmian w filtrze z czasem wygasa, więc prognoza na odległą datę
  /// nie przedłuża dawnego trendu, tylko poszerza przedział.
  StrengthForecast? forecast(List<StrengthSample> samples, DateTime date) {
    final analysis = analyze(samples);
    if (analysis == null) return null;
    final curve = analysis.curve;
    final filter = _Filter(this, curve.k);
    samples.forEach(filter.add);
    final level = filter.levelAt(date);
    final variance = filter.levelVarianceAt(date);
    final reps = _toFailure(samples.last).reps;
    final spread = _z80 * math.sqrt(variance + _extra(curve, reps));
    final estimates = analysis.estimates;
    final latest = estimates.last;
    final cutoff = latest.date.subtract(
      const Duration(days: StrengthForecast.trendDays),
    );
    final referenceIndex = estimates.lastIndexWhere(
      (estimate) => !estimate.date.isAfter(cutoff),
    );
    return StrengthForecast(
      estimate: OneRepMaxEstimate(
        date: date,
        kilograms: math.exp(level),
        lowKg: math.exp(level - spread),
        highKg: math.exp(level + spread),
      ),
      state: StrengthState(
        oneRepMaxKg: math.exp(level),
        k: curve.k,
        reserveCorrection: reserveCorrection,
      ),
      recentChange: referenceIndex < 0
          ? null
          : latest.kilograms / estimates[referenceIndex].kilograms - 1,
    );
  }
}

/// Filtr Kalmana z poziomem siły (log 1RM) i tempem zmian na dzień.
/// Tempo z czasem wygasa, żeby po przerwie nie przedłużać dawnego trendu.
class _Filter {
  _Filter(this.model, this.k);

  final ExperimentalModel model;
  final double k;

  double level = 0;
  double slope = 0;
  double _p00 = 0, _p01 = 0, _p11 = 0;
  DateTime? _last;

  double get levelVariance => _p00;

  double _observation(StrengthSample sample) {
    final n = model._toFailure(sample).reps;
    return math.log(sample.loadKg) + math.log(1 + (n - 1) / k);
  }

  double _noise(StrengthSample sample) {
    final n = model._toFailure(sample);
    final fromReserve = n.sd / (k + n.reps - 1);
    final fromCurve = 0.004 * math.max(n.reps - 6, 0);
    return ExperimentalModel._dayToDay * ExperimentalModel._dayToDay +
        fromReserve * fromReserve +
        fromCurve * fromCurve;
  }

  static double _days(DateTime from, DateTime to) =>
      to.difference(from).inMinutes / (24 * 60);

  /// Przesuwa stan do [date] bez nowej obserwacji.
  void _predict(DateTime date) {
    final dt = math.max(0.0, _days(_last!, date));
    const tau = ExperimentalModel._slopeMemoryDays;
    final keep = math.exp(-dt / tau);
    final carry = tau * (1 - keep);
    // x = F x, P = F P Fᵀ + Q dla F = [[1, carry], [0, keep]].
    level += carry * slope;
    slope *= keep;
    final p00 = _p00 + 2 * carry * _p01 + carry * carry * _p11;
    final p01 = keep * (_p01 + carry * _p11);
    final p11 = keep * keep * _p11;
    const ql = ExperimentalModel._levelNoise * ExperimentalModel._levelNoise;
    const qs = ExperimentalModel._slopeNoise * ExperimentalModel._slopeNoise;
    _p00 = p00 + ql * dt + qs * dt * dt * dt / 3;
    _p01 = p01 + qs * dt * dt / 2;
    _p11 = p11 + qs * dt;
    _last = date;
  }

  void add(StrengthSample sample) {
    final y = _observation(sample);
    final noise = _noise(sample);
    if (_last == null) {
      level = y;
      slope = 0;
      _p00 = noise + 0.05 * 0.05;
      _p01 = 0;
      _p11 = 0.002 * 0.002;
      _last = sample.date;
      return;
    }
    _predict(sample.date);
    final s = _p00 + noise;
    final gain0 = _p00 / s;
    final gain1 = _p01 / s;
    final innovation = y - level;
    level += gain0 * innovation;
    slope += gain1 * innovation;
    final p00 = _p00 - gain0 * _p00;
    final p01 = _p01 - gain0 * _p01;
    final p11 = _p11 - gain1 * _p01;
    _p00 = p00;
    _p01 = p01;
    _p11 = p11;
  }

  /// Wariancja poziomu przewidzianego na [date] bez zmiany stanu filtra.
  double levelVarianceAt(DateTime date) {
    final dt = math.max(0.0, _days(_last!, date));
    const tau = ExperimentalModel._slopeMemoryDays;
    final carry = tau * (1 - math.exp(-dt / tau));
    const ql = ExperimentalModel._levelNoise * ExperimentalModel._levelNoise;
    const qs = ExperimentalModel._slopeNoise * ExperimentalModel._slopeNoise;
    return _p00 +
        2 * carry * _p01 +
        carry * carry * _p11 +
        ql * dt +
        qs * dt * dt * dt / 3;
  }

  /// Poziom przewidziany na [date] bez zmiany stanu filtra.
  double levelAt(DateTime date) {
    final dt = math.max(0.0, _days(_last!, date));
    const tau = ExperimentalModel._slopeMemoryDays;
    return level + tau * (1 - math.exp(-dt / tau)) * slope;
  }
}

/// Średni błąd obu modeli w przewidywaniu kolejnego treningu.
class ModelComparison {
  const ModelComparison({
    required this.count,
    required this.classicErrorReps,
    required this.experimentalErrorReps,
  });

  /// Liczba treningów, na których porównano modele.
  final int count;

  /// Średni błąd bezwzględny w powtórzeniach.
  final double classicErrorReps;
  final double experimentalErrorReps;

  /// Najmniej porównań, od których wynik ma sens.
  static const minCount = 3;

  /// Porównuje modele na treningach z wpisanym RIR: przed każdym przewiduje,
  /// ile powtórzeń z RIR będzie przy użytym ciężarze; `null`, gdy porównań
  /// jest mniej niż [minCount].
  static ModelComparison? of(
    List<StrengthSample> samples, {
    OneRepMaxModel classic = const ClassicModel(),
    required OneRepMaxModel experimental,
  }) =>
      combine([measure(samples, classic: classic, experimental: experimental)]);

  /// Porównanie bez progu [minCount], do łączenia wielu ćwiczeń.
  static ModelComparison measure(
    List<StrengthSample> samples, {
    OneRepMaxModel classic = const ClassicModel(),
    required OneRepMaxModel experimental,
  }) {
    var count = 0;
    var classicSum = 0.0;
    var experimentalSum = 0.0;
    for (var index = 1; index < samples.length; index++) {
      final next = samples[index];
      if (next.source case ReserveSource.planned || ReserveSource.unknown) {
        continue;
      }
      final before = samples.sublist(0, index);
      final fromClassic = classic.stateAt(before, next.date);
      final fromExperimental = experimental.stateAt(before, next.date);
      if (fromClassic == null || fromExperimental == null) continue;
      final actual = next.reportedToFailure;
      classicSum += (fromClassic.repsAt(next) - actual).abs();
      experimentalSum += (fromExperimental.repsAt(next) - actual).abs();
      count++;
    }
    return ModelComparison(
      count: count,
      classicErrorReps: count == 0 ? 0 : classicSum / count,
      experimentalErrorReps: count == 0 ? 0 : experimentalSum / count,
    );
  }

  /// Średnia ważona liczbą porównań; `null`, gdy razem jest ich mniej niż
  /// [minCount].
  static ModelComparison? combine(Iterable<ModelComparison> parts) {
    var count = 0;
    var classic = 0.0;
    var experimental = 0.0;
    for (final part in parts) {
      count += part.count;
      classic += part.classicErrorReps * part.count;
      experimental += part.experimentalErrorReps * part.count;
    }
    if (count < minCount) return null;
    return ModelComparison(
      count: count,
      classicErrorReps: classic / count,
      experimentalErrorReps: experimental / count,
    );
  }
}

/// Kierunek zmian szacunku w ostatnich tygodniach.
enum TrendDirection {
  up('rośnie', 'rising'),
  flat('bez wyraźnej zmiany', 'no clear change'),
  down('spada', 'falling');

  const TrendDirection(this._polish, this._english);

  final String _polish;
  final String _english;

  String get label => tr(_polish, _english);
}

/// Prognoza siły na wybrany dzień.
class StrengthForecast {
  const StrengthForecast({
    required this.estimate,
    required this.state,
    this.recentChange,
  });

  /// Okno, z którego liczy się kierunek: ok. 3 tygodnie.
  static const trendDays = 21;

  /// Zmiany mniejsze niż ok. 4% to szum: tyle wynosi zmienność testu 1RM
  /// z dnia na dzień (Grgic 2020).
  static const noise = 0.04;

  /// 1RM na ten dzień z przedziałem 80%.
  final OneRepMaxEstimate estimate;

  /// Siła i krzywa powtórzeń na ten dzień (1RM ze środka przedziału).
  final StrengthState state;

  /// Zmiana szacunku w ostatnich [trendDays] dniach, np. 0,03 dla +3%;
  /// `null`, gdy historia jest krótsza.
  final double? recentChange;

  /// Kierunek; `null`, gdy historia jest za krótka.
  TrendDirection? get direction => switch (recentChange) {
    null => null,
    final change when change >= noise => TrendDirection.up,
    final change when change <= -noise => TrendDirection.down,
    _ => TrendDirection.flat,
  };
}
