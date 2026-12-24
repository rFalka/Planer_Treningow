import 'intensity.dart';
import 'language.dart';
import 'segment_length.dart';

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

/// Numer powtórzenia i liczba wszystkich, np. 4 z 5.
typedef RepeatNumber = ({int number, int count});

/// Jeden odcinek protokołu w kolejności wykonywania.
class ProtocolStep {
  const ProtocolStep(
    this.role,
    this.length, {
    this.intensity,
    this.interval = 0,
    this.repeat,
  });

  final StepRole role;
  final SegmentLength length;
  final Intensity? intensity;

  /// Numer interwału, od 1; 0 poza wysiłkiem.
  ///
  /// Odcinki wysiłku, między którymi nie ma przerwy, np. przy zmiennym
  /// tempie, należą do jednego interwału.
  final int interval;

  /// Powtórzenie wewnątrz interwału, np. 4. minuta z 5 w „5 × (30 s Z1 +
  /// 20 s Z3 + 10 s na maksa)”; `null`, gdy interwał się z nich nie składa.
  final RepeatNumber? repeat;

  /// Jak mocny jest odcinek, od 1 do 5, tak jak strefy. Sama prędkość albo
  /// moc tego nie mówi, więc wtedy decyduje rola: wysiłek jest intensywny,
  /// a reszta nie.
  int get level => intensity?.level ?? (role == StepRole.work ? 4 : 2);

  /// Czy to czas powyżej strefy Z2.
  bool get isHard => level > 2;

  /// Czy to dalszy ciąg interwału, do którego należy odcinek [previous].
  bool continues(ProtocolStep? previous) =>
      interval > 0 && interval == previous?.interval;
}

/// Łączna długość odcinków, np. „5 min” albo „400 m + 2 min”.
String describeLength(Iterable<ProtocolStep> steps) {
  var time = Duration.zero, meters = 0;
  for (final ProtocolStep(:length) in steps) {
    time += length.duration ?? Duration.zero;
    meters += length.meters ?? 0;
  }
  return [
    if (meters > 0) SegmentLength.distance(meters),
    if (time > Duration.zero) SegmentLength.time(time),
  ].join(' + ');
}
