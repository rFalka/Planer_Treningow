import 'package:material_ui/material_ui.dart';

/// Część raportu, którą można pominąć.
abstract interface class ReportSection {
  String get label;

  /// Czy jest też w wiadomości. Sam wykres widać tylko na obrazie.
  bool get isInMessage;
}

/// Podsumowanie dla podopiecznego: obraz albo zwykły tekst do komunikatora.
///
/// Wiadomość i obraz biorą treść stąd, więc zawsze mówią to samo. Podklasa
/// mówi, o czym jest raport, a wspólne są tytuł, komentarz i podpis.
abstract class Report {
  Report({required this.sections, String comment = '', this.author = ''})
    : comment = comment.trim();

  /// Wybrane części.
  final Set<ReportSection> sections;

  /// Kilka słów od trenera.
  final String comment;

  /// Podpis trenera; pusty, gdy go nie podał.
  final String author;

  String get title;

  /// Kiedy był trening albo cała seria; `null`, gdy nie wiadomo.
  String? get date;

  /// Nazwa pliku z obrazem, bez rozszerzenia.
  String get fileName;

  /// Dzień w nazwie pliku, np. „2026-06-20”.
  @protected
  static String dayOf(DateTime date) =>
      date.toLocal().toIso8601String().substring(0, 10);

  /// Akapity wiadomości między komentarzem a podpisem.
  List<String> get paragraphs;

  /// Części obrazu między komentarzem a podpisem.
  List<Widget> get parts;

  /// Cały raport jako zwykły tekst.
  String get message => [
    [title, ?date].join(', '),
    if (comment.isNotEmpty) comment,
    ...paragraphs,
    if (author.isNotEmpty) author,
  ].join('\n\n');
}
