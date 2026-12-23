import 'language.dart';

/// Dzień tygodnia, na który plan przewiduje trening. Kolejność jak
/// w kalendarzu, od poniedziałku.
enum Weekday {
  monday('Poniedziałek', 'Monday', 'Pn', 'Mo'),
  tuesday('Wtorek', 'Tuesday', 'Wt', 'Tu'),
  wednesday('Środa', 'Wednesday', 'Śr', 'We'),
  thursday('Czwartek', 'Thursday', 'Cz', 'Th'),
  friday('Piątek', 'Friday', 'Pt', 'Fr'),
  saturday('Sobota', 'Saturday', 'So', 'Sa'),
  sunday('Niedziela', 'Sunday', 'Nd', 'Su');

  const Weekday(
    this._polish,
    this._english,
    this._shortPolish,
    this._shortEnglish,
  );

  final String _polish;
  final String _english;
  final String _shortPolish;
  final String _shortEnglish;

  String get label => tr(_polish, _english);

  /// Skrót na przyciski, np. „Pn”.
  String get shortLabel => tr(_shortPolish, _shortEnglish);

  /// Dzień o nazwie [text], po polsku albo po angielsku; `null`, gdy [text]
  /// to coś innego albo coś więcej niż nazwa dnia.
  static Weekday? named(String text) {
    final name = text.trim().toLowerCase();
    return values
        .where(
          (day) =>
              day._polish.toLowerCase() == name ||
              day._english.toLowerCase() == name,
        )
        .firstOrNull;
  }
}
