/// Usuwa z wklejonego tekstu znaki, których nie widać na ekranie.
///
/// PDF i schowek Windows dokładają własne końce wierszy, twarde spacje
/// i znaki sterujące. Wiersz wygląda wtedy poprawnie, ale nie da się go
/// odczytać, a nazwa ćwiczenia różni się od takiej samej wpisanej ręcznie.
/// Po czyszczeniu zostaje to, co użytkownik widzi.
String cleanText(String text) => text
    .replaceAll('\r\n', '\n')
    .replaceAll(_lineBreaks, '\n')
    .replaceAll(_invisible, '')
    .replaceAll(_blanks, ' ');

/// Znaki, które edytor pokazuje jako przejście do nowego wiersza.
final _lineBreaks = RegExp('[\u000B\u000C\u2028\u2029]');

/// Znaki bez szerokości, np. miejsce, w którym PDF pozwala podzielić słowo.
final _invisible = RegExp('[\u200B\u2060\uFEFF\u00AD]');

/// Pozostałe znaki sterujące i nietypowe spacje. Jest wśród nich samotny `\r`,
/// który zostaje po sklejeniu dwóch wierszy z Windows.
final _blanks = RegExp(
  '[\u0000-\u0009\u000D-\u001F\u007F-\u00A0\u2000-\u200A\u202F\u205F\u3000]',
);
