import 'package:material_ui/material_ui.dart';

import '../../domain/endurance_protocol.dart';
import '../../domain/language.dart';
import '../../domain/protocol_draft.dart';
import '../editor/discard_guard.dart';
import '../editor/form_bar.dart';
import '../editor/form_errors.dart';
import '../editor/undo_messenger.dart';
import '../theme.dart';
import 'protocol_editor.dart';

/// Schemat treningu z komórek, takich samych jak w kreatorze planu. Zamknięcie
/// bez zapisu zwraca `null`.
class SchemeScreen extends StatefulWidget {
  const SchemeScreen({super.key, this.initial});

  /// Schemat do zmiany; `null` zaczyna od pustego.
  final EnduranceProtocol? initial;

  static Future<EnduranceProtocol?> open(
    BuildContext context, {
    EnduranceProtocol? initial,
  }) => Navigator.of(context).push(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => SchemeScreen(initial: initial),
    ),
  );

  @override
  State<SchemeScreen> createState() => _SchemeScreenState();
}

class _SchemeScreenState extends State<SchemeScreen> with UndoMessenger {
  final _form = GlobalKey<FormState>();
  late ProtocolDraft _draft = switch (widget.initial) {
    final protocol? => ProtocolDraft.of(protocol),
    null => ProtocolDraft(),
  };
  late final String _untouched;

  @override
  void initState() {
    super.initState();
    _untouched = '$_draft';
  }

  void _save() {
    if (showFormErrors(_form.currentState!)) return;
    Navigator.of(context).pop(_draft.read());
  }

  @override
  Widget build(BuildContext context) => DiscardGuard(
    hasChanges: () => '$_draft' != _untouched,
    message: tr(
      'Ten schemat nie jest jeszcze dopasowany do wykresu.',
      'This scheme has not been fitted to the chart yet.',
    ),
    child: withMessenger(
      Scaffold(
        appBar: FormBar(title: tr('Schemat treningu', 'Workout scheme')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(screenPadding),
          child: Form(
            key: _form,
            child: ProtocolEditor(
              draft: _draft,
              onChanged: (draft) => setState(() => _draft = draft),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(
            screenPadding,
            8,
            screenPadding,
            16,
          ),
          child: FilledButton(
            onPressed: _save,
            style: FilledButton.styleFrom(minimumSize: const Size(64, 56)),
            child: Text(tr('Dopasuj do wykresu', 'Fit to the chart')),
          ),
        ),
      ),
    ),
  );
}
