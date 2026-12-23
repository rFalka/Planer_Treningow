import 'package:material_ui/material_ui.dart';

import '../../domain/errors.dart';
import '../../domain/exercise.dart';
import '../../domain/exercise_library.dart';
import '../../domain/language.dart';
import '../widgets/number_field.dart';
import 'clean_text_formatter.dart';

/// Pole kreatora w zapisie z planu PDF: czyści wklejony tekst i sprawdza go
/// regułą z domeny.
class PlanField extends StatelessWidget {
  const PlanField({
    super.key,
    required this.controller,
    required this.label,
    this.fieldKey,
    this.hint,
    this.helper,
    this.check,
    this.number = false,
    this.lines = 1,
  });

  final TextEditingController controller;
  final String label;

  /// Klucz samego pola, żeby formularz mógł je sprawdzić od nowa.
  final GlobalKey<FormFieldState<String>>? fieldKey;
  final String? hint;
  final String? helper;

  /// Zgłasza [ValidationException], gdy tekst jest błędny.
  final void Function(String text)? check;
  final bool number;
  final int lines;

  @override
  Widget build(BuildContext context) => TextFormField(
    key: fieldKey,
    controller: controller,
    onTap: number ? () => selectAll(controller) : null,
    minLines: lines,
    maxLines: lines == 1 ? 1 : lines * 3,
    keyboardType: number
        ? const TextInputType.numberWithOptions(decimal: true)
        : lines == 1
        ? TextInputType.text
        : TextInputType.multiline,
    autovalidateMode: AutovalidateMode.onUnfocus,
    inputFormatters: [CleanTextFormatter(singleLine: lines == 1)],
    decoration: InputDecoration(
      labelText: label,
      // Podpowiedź zapisu ma być widoczna, zanim ktoś kliknie pole.
      floatingLabelBehavior: FloatingLabelBehavior.always,
      hintText: hint,
      hintMaxLines: lines,
      helperText: helper,
      helperMaxLines: 3,
      errorMaxLines: 4,
      alignLabelWithHint: true,
    ),
    validator: switch (check) {
      final check? => (text) => messageFrom(check, text ?? ''),
      null => null,
    },
  );
}

/// Uruchamia regułę z warstwy domenowej i zwraca jej komunikat o błędzie.
String? messageFrom(void Function(String text) check, String text) {
  try {
    check(text);
    return null;
  } on ValidationException catch (error) {
    return error.message;
  }
}

/// Nazwa ćwiczenia z podpowiedziami z planów. Wybranie podpowiedzi wypełnia
/// cały formularz, dlatego pojawiają się tylko przy nowym ćwiczeniu.
class ExerciseNameField extends StatelessWidget {
  const ExerciseNameField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.fieldKey,
    required this.library,
    required this.onSelected,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final GlobalKey<FormFieldState<String>> fieldKey;

  /// Skąd brać podpowiedzi; `null` przy zmianie istniejącego ćwiczenia.
  final ExerciseLibrary? library;
  final ValueChanged<Exercise> onSelected;

  @override
  Widget build(BuildContext context) => Autocomplete<Exercise>(
    textEditingController: controller,
    focusNode: focusNode,
    displayStringForOption: (exercise) => exercise.name,
    optionsBuilder: (value) => library?.search(value.text) ?? const [],
    onSelected: onSelected,
    fieldViewBuilder: (_, controller, focusNode, _) => TextFormField(
      key: fieldKey,
      controller: controller,
      focusNode: focusNode,
      autofocus: library != null,
      textCapitalization: TextCapitalization.sentences,
      inputFormatters: const [CleanTextFormatter(singleLine: true)],
      decoration: InputDecoration(
        labelText: tr('Nazwa ćwiczenia', 'Exercise name'),
        helperText: library == null
            ? null
            : tr(
                'Podpowiada ćwiczenia z Twoich planów',
                'Suggests exercises from your plans',
              ),
      ),
      validator: (text) => (text ?? '').trim().isEmpty
          ? tr('Wpisz nazwę ćwiczenia.', 'Enter the exercise name.')
          : null,
    ),
  );
}
