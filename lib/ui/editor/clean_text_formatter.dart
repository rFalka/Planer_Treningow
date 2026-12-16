import 'package:flutter/services.dart';

import '../../domain/text_cleaning.dart';

/// Czyści tekst w chwili wklejenia, żeby w polu nie było znaków, których
/// użytkownik nie widzi i nie może poprawić.
class CleanTextFormatter extends TextInputFormatter {
  const CleanTextFormatter({this.singleLine = false});

  /// W polu jednowierszowym koniec wiersza zamienia się w spację. Bez tego
  /// Flutter usunąłby go i skleił słowa: „WeightedPull-up”.
  final bool singleLine;

  String _clean(String text) {
    final cleaned = cleanText(text);
    return singleLine ? cleaned.replaceAll('\n', ' ') : cleaned;
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = _clean(newValue.text);
    if (text == newValue.text) return newValue;
    // Kursor zostaje za tym samym znakiem, choć tekst przed nim się skrócił.
    final before = newValue.selection.textBefore(newValue.text);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: _clean(before).length),
    );
  }
}
