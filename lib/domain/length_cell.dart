import 'errors.dart';
import 'language.dart';
import 'segment_length.dart';

/// Jednostka obok liczby w komórce z długością.
enum LengthUnit {
  minutes('min'),
  seconds('s'),
  meters('m'),
  kilometers('km');

  const LengthUnit(this.label);

  final String label;

  bool get isTime => this == minutes || this == seconds;

  /// Pełna nazwa do menu.
  String get fullName => switch (this) {
    minutes => tr('minuty', 'minutes'),
    seconds => tr('sekundy', 'seconds'),
    meters => tr('metry', 'meters'),
    kilometers => tr('kilometry', 'kilometers'),
  };
}

/// Długość odcinka w komórce kreatora: to, co wpisano, i jednostka obok.
/// Tekst może być jeszcze pusty albo błędny; sprawdza go dopiero [read].
class LengthCell {
  const LengthCell(this.text, this.unit);

  const LengthCell.empty([this.unit = LengthUnit.minutes]) : text = '';

  /// Najkrótszy zapis: „2” min, „90” s, „3:30” min, „800” m albo „5” km.
  factory LengthCell.of(SegmentLength length) {
    if (length.meters case final meters?) {
      return meters % 1000 == 0
          ? LengthCell('${meters ~/ 1000}', LengthUnit.kilometers)
          : LengthCell('$meters', LengthUnit.meters);
    }
    final seconds = length.duration!.inSeconds;
    return seconds % 60 != 0 && seconds < 120
        ? LengthCell('$seconds', LengthUnit.seconds)
        : LengthCell(_clock(seconds), LengthUnit.minutes);
  }

  final String text;
  final LengthUnit unit;

  bool get isEmpty => text.trim().isEmpty;

  LengthCell withText(String text) => LengthCell(text, unit);

  LengthCell withUnit(LengthUnit unit) => LengthCell(text, unit);

  /// Ułamek minuty jako minuty i sekundy: „1,5” to „1:30”. Klawiatura
  /// z cyframi nie ma dwukropka, a tak od razu widać, ile to czasu.
  LengthCell get tidied {
    final minutes = _number(text);
    if (unit != LengthUnit.minutes ||
        minutes == null ||
        minutes == minutes.roundToDouble()) {
      return this;
    }
    return withText(_clock((minutes * 60).round()));
  }

  /// Zgłasza [CellException] z krótkim komunikatem, bo mieści się pod
  /// komórką.
  SegmentLength read() {
    if (isEmpty) {
      throw CellException(tr('Wpisz długość.', 'Enter the length.'));
    }
    final value = _clockSeconds ?? _number(text);
    if (value == null || !(value > 0)) {
      throw CellException(tr('Wpisz liczbę.', 'Enter a number.'));
    }
    final length = _clockSeconds != null
        ? SegmentLength.time(Duration(seconds: value.round()))
        : switch (unit) {
            LengthUnit.minutes => SegmentLength.time(
              Duration(seconds: (value * 60).round()),
            ),
            LengthUnit.seconds => SegmentLength.time(
              Duration(seconds: value.round()),
            ),
            LengthUnit.meters => SegmentLength.distance(value.round()),
            LengthUnit.kilometers => SegmentLength.distance(
              (value * 1000).round(),
            ),
          };
    if ((length.duration ?? Duration.zero) > _longest ||
        (length.meters ?? 0) > _farthest) {
      throw CellException(tr('To za długo.', 'This is too long.'));
    }
    return length;
  }

  static const _longest = Duration(hours: 10);
  static const _farthest = 300 * 1000;

  /// Sekundy z zapisu „3:30”; `null`, gdy to zwykła liczba albo dystans.
  int? get _clockSeconds {
    if (!unit.isTime) return null;
    final match = RegExp(r'^(\d{1,3}):([0-5]\d)$').firstMatch(text.trim());
    return match == null
        ? null
        : int.parse(match[1]!) * 60 + int.parse(match[2]!);
  }

  static double? _number(String text) =>
      double.tryParse(text.trim().replaceFirst(',', '.'));

  static String _clock(int seconds) => seconds % 60 == 0
      ? '${seconds ~/ 60}'
      : '${seconds ~/ 60}:${'${seconds % 60}'.padLeft(2, '0')}';

  @override
  String toString() => '$text ${unit.label}';
}
