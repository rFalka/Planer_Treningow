import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/ui/formatting.dart';
import 'package:planer_treningow/ui/widgets/chart_axis.dart';

/// Miejsca, w których wiersz może się złamać, zaznaczone jako „|”: spacje
/// i kreski, za którymi nie ma znaku łączącego.
String _breaks(String text) => _mark(keepUnits(text));

String _mark(String text) => text
    .replaceAll(' ', '|')
    .replaceAll('\u00A0', ' ')
    .replaceAll(RegExp('–(?!\u2060)'), '–|')
    .replaceAll('\u2060', '');

void main() {
  test('czas ma godziny dopiero od 100 minut', () {
    String clock(int seconds) => formatClock(Duration(seconds: seconds));
    expect(clock(0), '0:00');
    expect(clock(65), '1:05');
    expect(clock(5999), '99:59');
    expect(clock(6000), '1:40:00');
    expect(clock(10 * 3600 + 47 * 60 + 3), '10:47:03');
  });

  test('czasy w jednej kolumnie mają taki sam zapis', () {
    List<String> clocks(List<int> seconds) =>
        formatClocks([for (final value in seconds) Duration(seconds: value)]);
    expect(clocks([4591, 65]), ['76:31', '1:05']);
    expect(clocks([4591, 7600, 65]), ['1:16:31', '2:06:40', '0:01:05']);
  });

  test('na długiej osi zostają same godziny', () {
    const axis = TimeAxis();
    String label(int minutes, int length) => axis.label(
      Duration(minutes: minutes),
      (from: Duration.zero, to: Duration(minutes: length)),
    );
    expect(label(60, 90), '60:00');
    expect([label(120, 600), label(600, 600)], ['2 h', '10 h']);
    expect(label(150, 160), '2:30:00');
  });

  test('różnica ma prawdziwy minus', () {
    expect(
      [formatSigned(14), formatSigned(0), formatSigned(-3)],
      ['+14', '0', '−3'],
    );
  });

  test('liczba zostaje w wierszu z tym, czego dotyczy', () {
    expect(_breaks('3 × 8–10 powt.'), '3 × 8–10 powt.');
    expect(_breaks('3 × 45 s'), '3 × 45 s');
    expect(_breaks('10 × 12 powt. co 1 min'), '10 × 12 powt.|co 1 min');
    expect(_breaks('maks. powt. w 1 min'), 'maks.|powt.|w 1 min');
    expect(
      _breaks('3 × 8–10 powt. + 2 zrzuty −20%'),
      '3 × 8–10 powt.|+|2 zrzuty|−20%',
    );
    expect(
      _breaks('10 × 16 kg + 7 × 10 kg · RIR 0'),
      '10 × 16 kg|+|7 × 10 kg|·|RIR 0',
    );
    expect(
      _breaks('4 rounds, 10 reps every 30 s'),
      '4|rounds,|10 reps|every 30 s',
    );
    expect(
      _breaks('4 min 90% HRmax → 5 min 95% FTP → 6 min RPE 8'),
      '4 min|90% HRmax|→|5 min|95% FTP|→|6 min|RPE 8',
    );
    expect(
      _breaks('4 × 30 s Z5, przerwa 2 min Z1'),
      '4 × 30 s Z5,|przerwa|2 min Z1',
    );
  });

  test('zakres nie łamie się po kresce', () {
    expect(_breaks('6–8 × 90%, 10–12 × 80%'), '6–8 × 90%,|10–12 × 80%');
    expect(_mark(noBreak('tętno 152–171')), 'tętno 152–171');
    expect(_mark('6–8'), '6–|8');
  });

  test('nawias i strony łamią się przed sobą, a nie w środku', () {
    expect(
      _breaks('2 × (12–15 + 4 × 3–5) powt.'),
      '2|×|(12–15|+|4 × 3–5)|powt.',
    );
    expect(_breaks('P: 3, L: 2 × 6–8 powt.'), 'P:|3,|L:|2|×|6–8 powt.');
  });
}
