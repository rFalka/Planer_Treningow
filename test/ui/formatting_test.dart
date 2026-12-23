import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/ui/formatting.dart';

/// Miejsca, w których wiersz może się złamać, zaznaczone jako „|”.
String _breaks(String text) =>
    keepUnits(text).replaceAll(' ', '|').replaceAll('\u00A0', ' ');

void main() {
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
  });

  test('nawias i strony łamią się przed sobą, a nie w środku', () {
    expect(
      _breaks('2 × (12–15 + 4 × 3–5) powt.'),
      '2|×|(12–15|+|4 × 3–5)|powt.',
    );
    expect(_breaks('P: 3, L: 2 × 6–8 powt.'), 'P:|3,|L:|2|×|6–8 powt.');
  });
}
