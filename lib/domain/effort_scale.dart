import 'errors.dart';
import 'formatting.dart';
import 'language.dart';

/// Stopień skali RPE dla treningu siłowego, w której wysiłek mierzy się
/// zapasem powtórzeń (Zourdos i in. 2016).
typedef EffortLevel = ({String rpe, String reserve, String description});

/// Skala od maksymalnego wysiłku w dół.
List<EffortLevel> get effortScale => [
  (
    rpe: '10',
    reserve: '0',
    description: tr(
      'Maksimum: ani powtórzenia, ani kilograma więcej',
      'Maximum: not one more rep, not one more kilogram',
    ),
  ),
  (
    rpe: formatNumber(9.5),
    reserve: '0',
    description: tr(
      'Bez kolejnego powtórzenia, ale dałoby się trochę dołożyć',
      'No more reps, but you could add a little weight',
    ),
  ),
  (
    rpe: '9',
    reserve: '1',
    description: tr('Jeszcze jedno powtórzenie', 'One more rep'),
  ),
  (
    rpe: formatNumber(8.5),
    reserve: '1–2',
    description: tr('Na pewno jedno, może dwa', 'One for sure, maybe two'),
  ),
  (
    rpe: '8',
    reserve: '2',
    description: tr('Jeszcze dwa powtórzenia', 'Two more reps'),
  ),
  (
    rpe: formatNumber(7.5),
    reserve: '2–3',
    description: tr('Na pewno dwa, może trzy', 'Two for sure, maybe three'),
  ),
  (
    rpe: '7',
    reserve: '3',
    description: tr('Jeszcze trzy powtórzenia', 'Three more reps'),
  ),
  (
    rpe: '5–6',
    reserve: '4–6',
    description: tr(
      'Duży zapas, trudny do oceny',
      'Plenty left, hard to judge',
    ),
  ),
  (rpe: '3–4', reserve: '–', description: tr('Lekko', 'Light effort')),
  (
    rpe: '1–2',
    reserve: '–',
    description: tr('Prawie bez wysiłku', 'Little to no effort'),
  ),
];

/// Miara wysiłku w planie: RPE albo zapas powtórzeń.
enum EffortUnit {
  rpe('RPE'),
  rir('RIR');

  const EffortUnit(this.label);

  final String label;

  EffortUnit get other => this == rpe ? rir : rpe;

  static final _value = RegExp(
    r'amrap|a|\d+(?:[.,]5(?!\d))?',
    caseSensitive: false,
  );

  /// To, co w zapisie może stać między liczbami.
  static final _between = RegExp(
    r'^(?:rpe|rir|[@~\s,;/–-])*$',
    caseSensitive: false,
  );

  /// Zamienia zapis z planu na drugą miarę, np. RPE „7-8-9” na RIR „3-2-1”.
  /// Wynik ma zapis kreatora: liczby z kreskami. Zgłasza błąd, gdy tekstu nie
  /// da się odczytać albo liczba jest poza skalą.
  String convert(String text) {
    final values = _value.allMatches(text).map((match) => match[0]!).toList();
    if (values.isEmpty || !_between.hasMatch(text.replaceAll(_value, ' '))) {
      throw ValidationException(
        this == rpe
            ? tr('Wpisz np. 7-8-9 albo 8,5.', 'Enter e.g. 7-8-9 or 8.5.')
            : tr('Wpisz np. 3-2-1 albo 2-2-A.', 'Enter e.g. 3-2-1 or 2-2-A.'),
      );
    }
    return values.map(_convertOne).join('-');
  }

  String _convertOne(String text) {
    // Seria do upadku: maksymalny wysiłek i ani powtórzenia zapasu.
    if (text.toLowerCase().startsWith('a')) return this == rpe ? '0' : '10';
    final value = double.parse(text.replaceFirst(',', '.'));
    switch (this) {
      case rpe:
        if (value < 5 || value > 10) {
          throw ValidationException(
            tr(
              'RPE podaj od 5 do 10. Niższe nie mówi o zapasie powtórzeń.',
              'Enter an RPE from 5 to 10. A lower one says nothing about reps '
                  'in reserve.',
            ),
          );
        }
        // Przy połówkach liczą się powtórzenia, których jest się pewnym.
        return '${(10 - value).floor()}';
      case rir:
        if (value > 5 || value != value.roundToDouble()) {
          throw ValidationException(
            tr(
              'RIR podaj jako liczbę całkowitą od 0 do 5.',
              'Enter the RIR as a whole number from 0 to 5.',
            ),
          );
        }
        return '${10 - value.round()}';
    }
  }

  /// Czy w zapisie [text] jest RPE z połówką, które w RIR nie ma jednej
  /// odpowiedzi.
  bool hasHalves(String text) =>
      this == rpe &&
      _value
          .allMatches(text)
          .any((match) => match[0]!.contains(RegExp('[.,]')));
}
