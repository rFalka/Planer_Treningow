import 'dart:math';

/// Identyfikator jest też nazwą pliku, stąd ograniczony zestaw znaków.
final _pattern = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

/// Czy [text] może być identyfikatorem planu, podopiecznego albo nadawcy.
/// Sprawdza się tak także to, co przychodzi w kodach od innych osób.
bool isIdentifier(String text) => _pattern.hasMatch(text);

/// Losowy identyfikator z 16 znaków. Nie mówi nic o osobie ani telefonie.
String randomIdentifier([Random? random]) {
  const characters = 'abcdefghijklmnopqrstuvwxyz0123456789';
  final source = random ?? Random.secure();
  return [
    for (var index = 0; index < 16; index++)
      characters[source.nextInt(characters.length)],
  ].join();
}
