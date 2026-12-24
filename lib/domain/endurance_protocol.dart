import 'errors.dart';
import 'formatting.dart';
import 'language.dart';
import 'protocol_part.dart';
import 'protocol_step.dart';

export 'protocol_part.dart';
export 'protocol_step.dart';
export 'segment_length.dart';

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
    if (intervals == 0) {
      throw ValidationException(
        tr(
          'Część główna to na razie sama przerwa. Dodaj wysiłek.',
          'The main part is only recovery so far. Add some work.',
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
    var interval = 1;
    for (final part in parts) {
      yield* part.steps(role, firstInterval: interval);
      interval += part.count;
    }
  }

  /// Liczba interwałów w części głównej.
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
  String get shortSummary {
    final work = [
      for (final part in main)
        if (part.count > 0) part.shortLabel,
    ];
    return [...work.take(2), if (work.length > 2) '…'].join(' → ');
  }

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
