import 'errors.dart';
import 'language.dart';
import 'segment_length.dart';

/// Jednostka obok liczby w komórce z długością.
enum LengthUnit {
  minutes('min', 60),
  seconds('s', 1),
  meters('m', 1),
  kilometers('km', 1000);

  const LengthUnit(this.label, this.size);

  final String label;

  /// Ile ma sekund albo metrów.
  final int size;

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
    final seconds = _amount;
    return unit == LengthUnit.minutes && seconds != null && seconds <= _longest
        ? withText(_clock(seconds.round()))
        : this;
  }

  /// Zgłasza [CellException] z krótkim komunikatem, bo mieści się pod
  /// komórką.
  SegmentLength read() {
    if (isEmpty) {
      throw CellException(tr('Wpisz długość.', 'Enter the length.'));
    }
    final amount = _amount;
    if (amount == null || !(amount > 0)) {
      throw CellException(tr('Wpisz liczbę.', 'Enter a number.'));
    }
    if (amount > (unit.isTime ? _longest : _farthest)) {
      throw CellException(tr('To za długo.', 'This is too long.'));
    }
    return unit.isTime
        ? SegmentLength.time(Duration(seconds: amount.round()))
        : SegmentLength.distance(amount.round());
  }

  /// Najwięcej sekund (10 godzin) i metrów (300 km) w jednym odcinku.
  static const _longest = 10 * 3600;
  static const _farthest = 300 * 1000;

  /// Wpisane sekundy albo metry; `null`, gdy to nie liczba. Czas może mieć
  /// zapis „3:30”.
  double? get _amount {
    final clock = unit.isTime
        ? RegExp(r'^(\d{1,3}):([0-5]\d)$').firstMatch(text.trim())
        : null;
    if (clock != null) {
      return int.parse(clock[1]!) * 60.0 + int.parse(clock[2]!);
    }
    final number = double.tryParse(text.trim().replaceFirst(',', '.'));
    return number == null ? null : number * unit.size;
  }

  static String _clock(int seconds) => seconds % 60 == 0
      ? '${seconds ~/ 60}'
      : '${seconds ~/ 60}:${'${seconds % 60}'.padLeft(2, '0')}';

  @override
  String toString() => '$text ${unit.label}';
}
