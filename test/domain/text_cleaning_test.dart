import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/plan_notation.dart';
import 'package:planer_treningow/domain/text_cleaning.dart';

void main() {
  test('ujednolica końce wierszy', () {
    expect(cleanText('a\r\nb\nc'), 'a\nb\nc');
    for (final sign in ['\u000B', '\u000C', '\u2028', '\u2029']) {
      expect(cleanText('a${sign}b'), 'a\nb');
    }
  });

  test('zamienia samotny \\r, tabulator i nietypowe spacje na spację', () {
    for (final sign in ['\r', '\t', '\u0002', '\u0085', '\u00A0', '\u202F']) {
      expect(cleanText('a${sign}b'), 'a b');
    }
  });

  test('usuwa znaki bez szerokości', () {
    for (final sign in ['\u200B', '\u2060', '\uFEFF', '\u00AD']) {
      expect(cleanText('a${sign}b'), 'ab');
    }
  });

  test('nie rusza zwykłego tekstu', () {
    const text = 'Zażółć gęślą jaźń – 75° „@ ~60%” & 2 × 6 😀\nDrugi wiersz';
    expect(cleanText(text), text);
  });

  test('uwagi z Windows sklejają się bez niewidocznych znaków', () {
    expect(parseNotes('- Form: full elbow\r\nlockout\rat the top\r\n- Two'), [
      'Form: full elbow lockout at the top',
      'Two',
    ]);
  });
}
