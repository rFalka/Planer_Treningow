/// Języki aplikacji. Nazwa języka jest zawsze w nim samym, żeby znalazł ją
/// także ktoś, kto nie zna tego ustawionego.
enum Language {
  polish('Polski', 'pl'),
  english('English', 'en');

  const Language(this.label, this.code);

  final String label;

  /// Kod ISO 639-1, np. „pl”.
  final String code;

  /// Język dla telefonu ustawionego na [code]: polski dla polskiego,
  /// angielski dla każdego innego.
  static Language forSystem(String code) =>
      code.toLowerCase() == polish.code ? polish : english;
}

/// Język, w którym aplikacja teraz mówi.
///
/// Jest wspólny dla całej aplikacji, bo teksty powstają także w domenie,
/// np. komunikaty o błędach i podpowiedzi asystenta. Ustawia go tylko
/// `PlannerApp`.
Language currentLanguage = Language.polish;

/// Tekst w bieżącym języku. Obie wersje stoją obok siebie, więc nie da się
/// zmienić jednej i zapomnieć o drugiej.
String tr(String polish, String english) => switch (currentLanguage) {
  Language.polish => polish,
  Language.english => english,
};
