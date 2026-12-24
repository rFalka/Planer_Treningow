import 'dart:math' as math;

import 'errors.dart';
import 'intensity.dart';
import 'language.dart';
import 'protocol_step.dart';
import 'segment_length.dart';

/// Odcinek poza powtórzeniami, np. przerwa „2 min Z1”.
typedef Segment = ({SegmentLength length, Intensity? intensity});

/// Element protokołu: tyle, ile trener dodaje jednym przyciskiem. Rozgrzewka,
/// część główna i rozchodzenie to kolejne elementy.
sealed class ProtocolPart {
  /// Najwięcej odcinków w jednym elemencie.
  static const maxIntervals = 200;

  /// Liczba interwałów, czyli odcinków wysiłku oddzielonych przerwami.
  int get count;

  /// Odcinki po kolei w części o roli [role]. Interwały części głównej
  /// numerują się od [firstInterval], a w rozgrzewce i rozchodzeniu wszystkie
  /// odcinki, także przerwy, mają tę samą rolę.
  Iterable<ProtocolStep> steps(StepRole role, {int firstInterval = 1});

  /// Około połowy pracy przy tej samej intensywności.
  ProtocolPart get halved;

  /// Zapis w języku [language], np. „6 × 2 min, przerwa 2 min Z1”. W części
  /// głównej ([isMain]) pomija „tempo docelowe”, bo to domyślna
  /// intensywność.
  String notation(Language language, {bool isMain = false});

  /// Sam wysiłek bez intensywności, np. „3 × 8 × 30 s”; pusty, gdy to
  /// przerwa.
  String get shortLabel;

  static ProtocolStep _rest(Segment pause, StepRole role) => ProtocolStep(
    role == StepRole.work ? StepRole.recovery : role,
    pause.length,
    intensity: pause.intensity,
  );

  static String _say(Language language, String polish, String english) =>
      language == Language.polish ? polish : english;

  /// Np. „2 min Z4”; bez tempa docelowego, gdy [hidesTarget].
  static String _describe(
    Object length,
    Intensity? intensity,
    Language language, {
    bool hidesTarget = false,
  }) => [
    length,
    if (intensity != null && !(hidesTarget && intensity is TargetIntensity))
      intensity.notation(language),
  ].join(' ');

  static String _describeRest(Segment pause, Language language) {
    final text = _describe(pause.length, pause.intensity, language);
    return _say(language, 'przerwa $text', '$text recovery');
  }

  @override
  String toString() => notation(Language.english);

  @override
  bool operator ==(Object other) =>
      other is ProtocolPart && other.toString() == toString();

  @override
  int get hashCode => toString().hashCode;
}

/// Odcinki, które powtarzają się [repeats] razy, a czasem w kilku seriach.
sealed class RepeatedPart extends ProtocolPart {
  RepeatedPart({
    this.repeats = 1,
    this.rounds = 1,
    this.recovery,
    this.roundRecovery,
  });

  /// Ile razy powtarza się układ odcinków w jednej serii.
  final int repeats;

  /// Liczba serii, np. 3 w „3 × (8 × 30 s)”.
  final int rounds;

  /// Przerwa między powtórzeniami.
  final Segment? recovery;

  /// Dłuższa przerwa między seriami; bez niej obowiązuje [recovery].
  final Segment? roundRecovery;

  /// Sprawdza liczby, gdy jedno powtórzenie ma [perRepeat] odcinków,
  /// a przerwę da się wstawić w [gaps] miejsc jednej serii.
  void _checkCounts({required int perRepeat, required int gaps}) {
    if (repeats < 1 ||
        rounds < 1 ||
        repeats * rounds * perRepeat > ProtocolPart.maxIntervals) {
      throw ValidationException(
        tr(
          'Odcinków może być od 1 do ${ProtocolPart.maxIntervals}.',
          'There can be 1 to ${ProtocolPart.maxIntervals} intervals.',
        ),
      );
    }
    if (recovery != null && gaps == 0) {
      throw ValidationException(
        tr(
          'Przerwa jest między odcinkami, więc potrzeba co najmniej dwóch.',
          'Recovery goes between intervals, so at least two are needed.',
        ),
      );
    }
    if (roundRecovery != null && rounds == 1) {
      throw ValidationException(
        tr(
          'Przerwa między seriami wymaga co najmniej dwóch serii.',
          'Recovery between sets needs at least two sets.',
        ),
      );
    }
    if (rounds > 1 && gaps == 0) {
      throw ValidationException(
        tr(
          'Seria musi mieć co najmniej dwa odcinki.',
          'A set needs at least two intervals.',
        ),
      );
    }
  }

  /// Przerwa przed powtórzeniem [repeat] w serii [round], licząc od zera;
  /// `null` na początku i gdy przerwy nie ma.
  Segment? _pauseBefore(int round, int repeat) => repeat > 0
      ? recovery
      : round > 0
      ? roundRecovery ?? recovery
      : null;

  /// Zapis [work] razem z powtórzeniami, seriami i przerwami.
  String _repeated(String work, Language language) {
    final inRound = [
      repeats > 1 ? '$repeats × $work' : work,
      if (recovery case final pause?)
        ProtocolPart._describeRest(pause, language),
    ].join(', ');
    if (rounds == 1) return inRound;
    return [
      '$rounds × ($inRound)',
      if (roundRecovery case final pause?)
        _describeBetweenSets(pause, language),
    ].join(', ');
  }

  static String _describeBetweenSets(Segment pause, Language language) {
    final text = ProtocolPart._describe(
      pause.length,
      pause.intensity,
      language,
    );
    return ProtocolPart._say(
      language,
      'między seriami $text',
      '$text between sets',
    );
  }

  String _shortRepeated(String work) => [
    if (rounds > 1) '$rounds',
    if (repeats > 1) '$repeats',
    work,
  ].join(' × ');
}

/// Odcinki o jednej intensywności, z taką samą przerwą po każdym.
///
/// Opisuje większość układów z planów: ciągły wysiłek, równe interwały,
/// piramidę (kilka różnych [lengths]) i serie interwałów ([rounds]).
final class IntervalPart extends RepeatedPart {
  IntervalPart({
    required List<SegmentLength> lengths,
    this.intensity,
    super.repeats,
    super.rounds,
    super.recovery,
    super.roundRecovery,
  }) : lengths = List.unmodifiable(lengths) {
    if (lengths.isEmpty) {
      throw ValidationException(
        tr('Brakuje długości odcinka.', 'The interval length is missing.'),
      );
    }
    if (lengths.any((length) => length.isTimed != lengths.first.isTimed)) {
      throw ValidationException(
        tr(
          'Odcinki jednej piramidy podaj wszystkie na czas albo wszystkie na '
              'dystans.',
          'Give all intervals of one pyramid as time or all as distance.',
        ),
      );
    }
    _checkCounts(perRepeat: lengths.length, gaps: lengths.length * repeats - 1);
  }

  /// Długości kolejnych odcinków jednego powtórzenia; więcej niż jedna to
  /// piramida, np. 4-6-8-6-4 min.
  final List<SegmentLength> lengths;

  /// Intensywność odcinków; `null`, gdy zapis jej nie podaje.
  final Intensity? intensity;

  @override
  int get count => rounds * repeats * lengths.length;

  @override
  Iterable<ProtocolStep> steps(StepRole role, {int firstInterval = 1}) sync* {
    var interval = firstInterval;
    for (var round = 0; round < rounds; round++) {
      for (var repeat = 0; repeat < repeats; repeat++) {
        for (final (index, length) in lengths.indexed) {
          final pause = index > 0 ? recovery : _pauseBefore(round, repeat);
          if (pause != null) yield ProtocolPart._rest(pause, role);
          yield ProtocolStep(
            role,
            length,
            intensity: intensity,
            interval: role == StepRole.work ? interval++ : 0,
          );
        }
      }
    }
  }

  /// Mniej powtórzeń, a gdy ich nie ma, krótszy wysiłek. Serie interwałów
  /// tracą powtórzenia, a nie całe serie, żeby zachować swój układ.
  @override
  IntervalPart get halved {
    if (repeats == 1) {
      return IntervalPart(
        lengths: [for (final length in lengths) length.half],
        intensity: intensity,
        rounds: rounds,
        recovery: recovery,
        roundRecovery: roundRecovery,
      );
    }
    final left = (repeats + 1) ~/ 2;
    if (left * lengths.length > 1) {
      return IntervalPart(
        lengths: lengths,
        intensity: intensity,
        repeats: left,
        rounds: rounds,
        recovery: recovery,
        roundRecovery: roundRecovery,
      );
    }
    // Po jednym odcinku w serii: same serie stają się powtórzeniami.
    return IntervalPart(
      lengths: lengths,
      intensity: intensity,
      repeats: rounds,
      recovery: rounds > 1 ? roundRecovery ?? recovery : null,
    );
  }

  @override
  String notation(Language language, {bool isMain = false}) => _repeated(
    ProtocolPart._describe(
      lengthsLabel,
      intensity,
      language,
      hidesTarget: isMain,
    ),
    language,
  );

  @override
  String get shortLabel => _shortRepeated(lengthsLabel);

  /// Długości, np. „2 min” albo „4-6-8-6-4 min”.
  String get lengthsLabel {
    if (lengths.length == 1) return '${lengths.single}';
    final (values, unit) = lengths.first.isTimed
        ? lengths.every((length) => length.duration!.inSeconds % 60 == 0)
              ? (
                  [for (final length in lengths) length.duration!.inMinutes],
                  'min',
                )
              : (
                  [for (final length in lengths) length.duration!.inSeconds],
                  's',
                )
        : lengths.every((length) => length.meters! % 1000 == 0)
        ? ([for (final length in lengths) length.meters! ~/ 1000], 'km')
        : ([for (final length in lengths) length.meters!], 'm');
    return '${values.join('-')} $unit';
  }
}

/// Odcinek układu, w którym każdy ma własną intensywność.
class Stage {
  const Stage(this.length, {this.intensity, this.isRest = false});

  final SegmentLength length;
  final Intensity? intensity;

  /// Czy to przerwa. Kończy interwał, a lekki odcinek wysiłku nie.
  final bool isRest;

  Stage get halved => isRest ? this : Stage(length.half, intensity: intensity);

  String _notation(Language language, {required bool isMain}) => isRest
      ? ProtocolPart._describeRest((
          length: length,
          intensity: intensity,
        ), language)
      : ProtocolPart._describe(
          length,
          intensity,
          language,
          hidesTarget: isMain,
        );
}

/// Odcinki o różnej intensywności, które przechodzą jeden w drugi bez
/// przerwy, np. „5 × (1 min 30 s Z5 + 3 min 30 s Z4), przerwa 3 min Z1”.
///
/// Opisuje zmienne tempo, narastający wysiłek i interwały, z których każdy ma
/// inną długość i inną przerwę.
final class SequencePart extends RepeatedPart {
  SequencePart({
    required List<Stage> stages,
    super.repeats,
    super.rounds,
    super.recovery,
    super.roundRecovery,
  }) : stages = List.unmodifiable(stages) {
    if (stages.length < 2) {
      throw ValidationException(
        tr('Podaj co najmniej dwa odcinki.', 'Give at least two intervals.'),
      );
    }
    if (stages.every((stage) => stage.isRest)) {
      throw ValidationException(
        tr(
          'Same przerwy to nie wysiłek. Dodaj odcinek.',
          'Recoveries alone are not work. Add an interval.',
        ),
      );
    }
    _checkCounts(perRepeat: stages.length, gaps: repeats - 1);
  }

  final List<Stage> stages;

  @override
  late final int count = steps(StepRole.work)
      .fold(0, (count, step) => math.max(count, step.interval));

  /// Czy kolejne powtórzenia łączą się w jeden interwał.
  bool get _isUnbroken =>
      repeats > 1 && recovery == null && !stages.any((stage) => stage.isRest);

  @override
  Iterable<ProtocolStep> steps(StepRole role, {int firstInterval = 1}) sync* {
    var interval = firstInterval - 1;
    var isAfterRest = true;
    for (var round = 0; round < rounds; round++) {
      for (var repeat = 0; repeat < repeats; repeat++) {
        if (_pauseBefore(round, repeat) case final pause?) {
          yield ProtocolPart._rest(pause, role);
          isAfterRest = true;
        }
        for (final stage in stages) {
          if (stage.isRest) {
            yield ProtocolPart._rest((
              length: stage.length,
              intensity: stage.intensity,
            ), role);
            isAfterRest = true;
            continue;
          }
          if (isAfterRest) interval++;
          isAfterRest = false;
          yield ProtocolStep(
            role,
            stage.length,
            intensity: stage.intensity,
            interval: role == StepRole.work ? interval : 0,
            repeat: _isUnbroken ? (number: repeat + 1, count: repeats) : null,
          );
        }
      }
    }
  }

  /// Mniej powtórzeń, a gdy ich nie ma, krótsze odcinki. Przerwy zostają.
  @override
  SequencePart get halved {
    if (repeats == 1) {
      return SequencePart(stages: [for (final stage in stages) stage.halved]);
    }
    final left = (repeats + 1) ~/ 2;
    return left > 1
        ? SequencePart(
            stages: stages,
            repeats: left,
            rounds: rounds,
            recovery: recovery,
            roundRecovery: roundRecovery,
          )
        // Po jednym powtórzeniu w serii: same serie stają się powtórzeniami.
        : SequencePart(
            stages: stages,
            repeats: rounds,
            recovery: rounds > 1 ? roundRecovery ?? recovery : null,
          );
  }

  @override
  String notation(Language language, {bool isMain = false}) {
    final inside = [
      for (final stage in stages) stage._notation(language, isMain: isMain),
    ].join(' + ');
    return _repeated('($inside)', language);
  }

  @override
  String get shortLabel {
    final lengths = [
      for (final stage in stages)
        if (!stage.isRest) '${stage.length}',
    ].join(' + ');
    return _shortRepeated(repeats * rounds > 1 ? '($lengths)' : lengths);
  }
}

/// Przerwa między dwoma elementami, np. po interwałach, a przed piramidą.
final class RestPart extends ProtocolPart {
  RestPart(this.length, {this.intensity});

  final SegmentLength length;
  final Intensity? intensity;

  Segment get _segment => (length: length, intensity: intensity);

  @override
  int get count => 0;

  @override
  Iterable<ProtocolStep> steps(StepRole role, {int firstInterval = 1}) => [
    ProtocolPart._rest(_segment, role),
  ];

  /// Lżejszy trening ma mniej pracy, a nie odpoczynku.
  @override
  RestPart get halved => this;

  @override
  String notation(Language language, {bool isMain = false}) =>
      ProtocolPart._describeRest(_segment, language);

  @override
  String get shortLabel => '';
}

/// Zapis kilku elementów po kolei, np. „6 min Z2 → 2 min Z4 → 2 min Z2”.
String formatParts(
  List<ProtocolPart> parts, {
  Language? language,
  bool isMain = false,
}) => [
  for (final part in parts)
    part.notation(language ?? currentLanguage, isMain: isMain),
].join(' → ');
