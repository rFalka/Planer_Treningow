import 'endurance_equipment.dart';
import 'errors.dart';
import 'formatting.dart';
import 'language.dart';
import 'set_result.dart';
import 'stair_machine.dart';

/// Wykonany odcinek: numer w protokole, początek od startu protokołu i czas
/// bez pauz.
///
/// Początek liczy się razem z pauzami, żeby później dało się dopasować
/// odcinki do zapisu tętna z zegarka.
typedef Lap = ({int step, Duration start, Duration duration});

/// Wynik całego protokołu: wykonane odcinki i to, co ćwiczący wpisał na
/// koniec. Prędkość, moc albo poziom są jedne, bo w protokole się nie
/// zmieniają.
class EnduranceResult extends SetResult {
  EnduranceResult({
    required this.startedAt,
    required List<Lap> laps,
    this.metric,
    this.output,
    this.incline,
    this.stepsPerMinute,
    this.machine,
    this.effort,
  }) : laps = List.unmodifiable(laps),
       super(
         measure: Measure.seconds,
         value: laps.fold(0, (sum, lap) => sum + lap.duration.inSeconds),
       ) {
    if (laps.isEmpty) {
      throw ValidationException(
        tr('Wynik nie ma żadnego odcinka.', 'The result has no intervals.'),
      );
    }
    if (output case final output?) metric!.check(output);
    if (incline case final incline? when !(incline >= 0 && incline <= 40)) {
      throw ValidationException(
        tr('Nachylenie: podaj od 0 do 40%.', 'Incline: enter 0 to 40%.'),
      );
    }
    if (stepsPerMinute case final steps? when steps < 10 || steps > 250) {
      throw ValidationException(
        tr(
          'Kroki na minutę: podaj od 10 do 250.',
          'Steps per minute: enter 10 to 250.',
        ),
      );
    }
    if (effort case final effort? when effort < 1 || effort > 10) {
      throw ValidationException(
        tr('RPE: podaj od 1 do 10.', 'RPE: enter 1 to 10.'),
      );
    }
  }

  /// Dłużej niż dobę nikt nie ćwiczy; większa liczba to błąd zapisu.
  @override
  int get maxValue => const Duration(days: 1).inSeconds;

  /// Kiedy zaczął się pierwszy odcinek.
  final DateTime startedAt;
  final List<Lap> laps;

  /// Co oznacza [output]; `null`, gdy sprzęt niczego nie pokazuje.
  final EnduranceMetric? metric;

  /// Prędkość, poziom, moc albo czas na 500 m w odcinkach wysiłku.
  final double? output;

  /// Nachylenie bieżni w procentach.
  final double? incline;

  /// Kroki na minutę z ekranu schodów, do dokładnego przewyższenia.
  final int? stepsPerMinute;

  /// Schody, na których był trening. Zapisują się z wynikiem, bo ćwiczący
  /// może zmienić siłownię, a trener widzi wyniki z różnych maszyn.
  final StairMachine? machine;

  /// Odczuwalny wysiłek całego treningu (RPE) od 1 do 10.
  final int? effort;

  Duration get time => Duration(seconds: value);

  /// Koniec ostatniego odcinka na zegarze, więc razem z pauzami.
  DateTime get endedAt => startedAt.add(laps.last.start + laps.last.duration);

  /// Np. „34 min · 10,5 km/h · 18% · RPE 8”.
  @override
  String get summary => [
    formatDuration(time),
    if (output case final output?) metric!.format(output),
    if (stepsPerMinute case final steps?)
      tr('$steps kroków/min', '$steps steps/min'),
    if (incline case final incline?) '${formatNumber(incline)}%',
    if (effort case final effort?) 'RPE $effort',
  ].join(' · ');
}
