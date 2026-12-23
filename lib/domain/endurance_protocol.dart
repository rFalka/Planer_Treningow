import 'errors.dart';
import 'formatting.dart';
import 'intensity.dart';
import 'language.dart';

/// Długość odcinka: czas albo dystans. Odcinek na czas kończy się sam,
/// a na dystans po dotknięciu, bo aplikacja nie mierzy drogi.
class SegmentLength {
  SegmentLength.time(Duration this.duration) : meters = null {
    if (duration! < const Duration(seconds: 1)) {
      throw ValidationException(
        tr(
          'Odcinek musi trwać co najmniej 1 s.',
          'An interval must last at least 1 s.',
        ),
      );
    }
  }

  SegmentLength.distance(int this.meters) : duration = null {
    if (meters! < 1) {
      throw ValidationException(
        tr(
          'Odcinek musi mieć co najmniej 1 m.',
          'An interval must be at least 1 m.',
        ),
      );
    }
  }

  /// `null` w odcinku na dystans.
  final Duration? duration;

  /// `null` w odcinku na czas.
  final int? meters;

  bool get isTimed => duration != null;

  /// Połowa odcinka: czas do 30 s, dystans do 100 m, krótsze dokładniej.
  SegmentLength get half => switch (duration) {
    final duration? => SegmentLength.time(
      Duration(seconds: _half(duration.inSeconds, step: 30)),
    ),
    null => SegmentLength.distance(_half(meters!, step: 100)),
  };

  static int _half(int value, {required int step}) {
    final rounded = (value / 2 / step).round() * step;
    return rounded > 0 ? rounded : (value + 1) ~/ 2;
  }

  @override
  bool operator ==(Object other) =>
      other is SegmentLength &&
      other.duration == duration &&
      other.meters == meters;

  @override
  int get hashCode => Object.hash(duration, meters);

  @override
  String toString() => switch (duration) {
    final duration? => formatDuration(duration),
    null when meters! % 1000 == 0 => '${meters! ~/ 1000} km',
    null => '$meters m',
  };
}

/// Odcinek poza powtórzeniami, np. przerwa „2 min Z1”.
typedef Segment = ({SegmentLength length, Intensity? intensity});

/// Część protokołu: jeden odcinek albo odcinki powtarzane z przerwami.
///
/// Jedna klasa opisuje wszystkie rodzaje z planów: ciągły wysiłek, równe
/// interwały, piramidę (kilka różnych [lengths]) i serie interwałów
/// ([rounds]). Rozgrzewka i rozchodzenie to zwykle kilka takich części.
class ProtocolPart {
  ProtocolPart({
    required List<SegmentLength> lengths,
    this.intensity,
    this.repeats = 1,
    this.rounds = 1,
    this.recovery,
    this.roundRecovery,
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
    if (repeats < 1 || rounds < 1 || count > maxIntervals) {
      throw ValidationException(
        tr(
          'Odcinków może być od 1 do $maxIntervals.',
          'There can be 1 to $maxIntervals intervals.',
        ),
      );
    }
    if (recovery != null && lengths.length * repeats == 1) {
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
    if (rounds > 1 && lengths.length * repeats == 1) {
      throw ValidationException(
        tr(
          'Seria musi mieć co najmniej dwa odcinki.',
          'A set needs at least two intervals.',
        ),
      );
    }
  }

  static const maxIntervals = 200;

  /// Długości kolejnych odcinków jednego powtórzenia; więcej niż jedna to
  /// piramida, np. 4-6-8-6-4 min.
  final List<SegmentLength> lengths;

  /// Intensywność odcinków; `null`, gdy zapis jej nie podaje.
  final Intensity? intensity;

  /// Ile razy powtarza się [lengths] w jednej serii.
  final int repeats;

  /// Liczba serii, np. 3 w „3 × (8 × 30 s)”.
  final int rounds;

  /// Przerwa między odcinkami.
  final Segment? recovery;

  /// Dłuższa przerwa między seriami; bez niej obowiązuje [recovery].
  final Segment? roundRecovery;

  /// Liczba wszystkich odcinków wysiłku.
  int get count => rounds * repeats * lengths.length;

  /// Około połowy pracy przy tej samej intensywności: mniej powtórzeń,
  /// a gdy ich nie ma, krótszy wysiłek. Serie interwałów tracą powtórzenia,
  /// a nie całe serie, żeby zachować swój układ.
  ProtocolPart get halved {
    if (repeats == 1) {
      return ProtocolPart(
        lengths: [for (final length in lengths) length.half],
        intensity: intensity,
        rounds: rounds,
        recovery: recovery,
        roundRecovery: roundRecovery,
      );
    }
    final left = (repeats + 1) ~/ 2;
    if (left * lengths.length > 1) {
      return ProtocolPart(
        lengths: lengths,
        intensity: intensity,
        repeats: left,
        rounds: rounds,
        recovery: recovery,
        roundRecovery: roundRecovery,
      );
    }
    // Po jednym odcinku w serii: same serie stają się powtórzeniami.
    return ProtocolPart(
      lengths: lengths,
      intensity: intensity,
      repeats: rounds,
      recovery: rounds > 1 ? roundRecovery ?? recovery : null,
    );
  }

  /// Zapis w języku [language], np. „6 × 2 min, przerwa 2 min Z1”. W części
  /// głównej ([isMain]) pomija „tempo docelowe”, bo to domyślna
  /// intensywność.
  String notation(Language language, {bool isMain = false}) {
    String say(String polish, String english) =>
        language == Language.polish ? polish : english;
    String describe(Segment segment) => [
      segment.length,
      if (segment.intensity case final intensity?) intensity.notation(language),
    ].join(' ');

    final work = [
      lengthsLabel,
      if (intensity case final intensity?
          when !(isMain && intensity is TargetIntensity))
        intensity.notation(language),
    ].join(' ');
    final inRound = [
      repeats > 1 ? '$repeats × $work' : work,
      if (recovery case final recovery?)
        say('przerwa ${describe(recovery)}', '${describe(recovery)} recovery'),
    ].join(', ');
    if (rounds == 1) return inRound;
    return [
      '$rounds × ($inRound)',
      if (roundRecovery case final recovery?)
        say(
          'między seriami ${describe(recovery)}',
          '${describe(recovery)} between sets',
        ),
    ].join(', ');
  }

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

  @override
  String toString() => notation(Language.english);

  @override
  bool operator ==(Object other) =>
      other is ProtocolPart && other.toString() == toString();

  @override
  int get hashCode => toString().hashCode;
}

/// Zapis kilku części po kolei, np. „6 min Z2 → 2 min Z4 → 2 min Z2”.
String formatParts(
  List<ProtocolPart> parts, {
  Language? language,
  bool isMain = false,
}) => [
  for (final part in parts)
    part.notation(language ?? currentLanguage, isMain: isMain),
].join(' → ');

/// Rola odcinka w treningu.
enum StepRole {
  warmUp,
  work,
  recovery,
  coolDown;

  String get label => switch (this) {
    warmUp => tr('Rozgrzewka', 'Warm-up'),
    work => tr('Wysiłek', 'Work'),
    recovery => tr('Przerwa', 'Recovery'),
    coolDown => tr('Rozchodzenie', 'Cooldown'),
  };
}

/// Jeden odcinek protokołu w kolejności wykonywania.
class ProtocolStep {
  const ProtocolStep(
    this.role,
    this.length, {
    this.intensity,
    this.interval = 0,
  });

  final StepRole role;
  final SegmentLength length;
  final Intensity? intensity;

  /// Numer odcinka wysiłku, od 1; 0 poza wysiłkiem.
  final int interval;

  /// Czy to czas powyżej strefy Z2. Sama prędkość albo moc tego nie mówi,
  /// więc wtedy decyduje rola: wysiłek jest intensywny, a reszta nie.
  bool get isHard => switch (intensity?.isEasy) {
    final isEasy? => !isEasy,
    null => role == StepRole.work,
  };
}

/// Cały protokół: rozgrzewka, część główna i rozchodzenie.
class EnduranceProtocol {
  EnduranceProtocol({
    required List<ProtocolPart> main,
    List<ProtocolPart> warmUp = const [],
    List<ProtocolPart> coolDown = const [],
  }) : warmUp = List.unmodifiable(warmUp),
       main = List.unmodifiable(main),
       coolDown = List.unmodifiable(coolDown) {
    if (main.isEmpty) {
      throw ValidationException(
        tr(
          'Protokół musi mieć część główną.',
          'The protocol must have a main part.',
        ),
      );
    }
  }

  final List<ProtocolPart> warmUp;
  final List<ProtocolPart> main;
  final List<ProtocolPart> coolDown;

  /// Odcinki po kolei, od rozgrzewki.
  late final List<ProtocolStep> steps = List.unmodifiable([
    ..._flatten(warmUp, StepRole.warmUp),
    ..._flatten(main, StepRole.work),
    ..._flatten(coolDown, StepRole.coolDown),
  ]);

  static Iterable<ProtocolStep> _flatten(
    List<ProtocolPart> parts,
    StepRole role,
  ) sync* {
    final isMain = role == StepRole.work;
    var interval = 0;
    for (final part in parts) {
      for (var round = 0; round < part.rounds; round++) {
        for (var repeat = 0; repeat < part.repeats; repeat++) {
          for (final (index, length) in part.lengths.indexed) {
            final startsRound = repeat == 0 && index == 0;
            final pause = !startsRound
                ? part.recovery
                : round > 0
                ? part.roundRecovery ?? part.recovery
                : null;
            if (pause != null) {
              yield ProtocolStep(
                isMain ? StepRole.recovery : role,
                pause.length,
                intensity: pause.intensity,
              );
            }
            yield ProtocolStep(
              role,
              length,
              intensity: part.intensity,
              interval: isMain ? ++interval : 0,
            );
          }
        }
      }
    }
  }

  /// Liczba odcinków wysiłku w części głównej.
  int get intervals => main.fold(0, (sum, part) => sum + part.count);

  /// Łączny czas odcinków na czas, razem z rozgrzewką.
  Duration get time => steps.fold(
    Duration.zero,
    (sum, step) => sum + (step.length.duration ?? Duration.zero),
  );

  /// Łączny dystans odcinków na dystans.
  int get meters =>
      steps.fold(0, (sum, step) => sum + (step.length.meters ?? 0));

  /// Ile to razem trwa, np. „42 min” albo „20 min + 4,8 km”.
  String get total => [
    if (time > Duration.zero) formatDuration(time),
    if (meters > 0) formatDistance(meters),
  ].join(' + ');

  /// Około połowy pracy przy tej samej intensywności, z tą samą rozgrzewką
  /// i rozchodzeniem.
  EnduranceProtocol get halved =>
      withMain([for (final part in main) part.halved]);

  EnduranceProtocol withMain(List<ProtocolPart> main) =>
      EnduranceProtocol(warmUp: warmUp, main: main, coolDown: coolDown);

  /// Część główna w bieżącym języku.
  String get summary => formatParts(main, isMain: true);

  /// Całość w bieżącym języku, np. „6 min → 4 × 4 min, przerwa 3 min → 9 min”.
  String get outline => [
    if (warmUp.isNotEmpty) formatParts(warmUp),
    summary,
    if (coolDown.isNotEmpty) formatParts(coolDown),
  ].join(' → ');

  /// Część główna bez przerw i intensywności, np. „3 × 8 × 30 s”.
  String get shortSummary => [
    for (final part in main.take(2))
      [
        if (part.rounds > 1) '${part.rounds}',
        if (part.repeats > 1) '${part.repeats}',
        part.lengthsLabel,
      ].join(' × '),
    if (main.length > 2) '…',
  ].join(' → ');

  @override
  bool operator ==(Object other) =>
      other is EnduranceProtocol && other.toString() == toString();

  @override
  int get hashCode => toString().hashCode;

  @override
  String toString() => [
    formatParts(warmUp, language: Language.english),
    formatParts(main, language: Language.english, isMain: true),
    formatParts(coolDown, language: Language.english),
  ].join(' | ');
}
