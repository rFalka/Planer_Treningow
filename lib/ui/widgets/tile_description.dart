import 'package:material_ui/material_ui.dart';

/// Opis pod tytułem wiersza listy, z odstępem od tytułu.
///
/// `ListTile` stawia opis tuż pod tytułem, przez co pogrubiony tytuł zlewa
/// się z opisem.
class TileDescription extends StatelessWidget {
  const TileDescription(this.text, {super.key});

  final String text;

  static const gap = 5.0;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: gap),
    child: Text(text),
  );
}
