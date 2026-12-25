import 'package:material_ui/material_ui.dart';

import '../../domain/errors.dart';
import '../../domain/language.dart';
import '../../domain/plan_block.dart';
import '../../domain/set_pattern/pyramid_draft.dart';
import '../../domain/week_change.dart';
import '../theme.dart';
import 'discard_guard.dart';
import 'form_bar.dart';
import 'form_errors.dart';
import 'pyramid_rows.dart';
import 'week_stepper.dart';

/// Piramida od wybranego tygodnia bloku. Zaczyna od tej, która obowiązuje
/// wcześniej, więc wystarczy zmienić pojedyncze liczby.
class PyramidChangeScreen extends StatefulWidget {
  const PyramidChangeScreen({
    super.key,
    required this.weeks,
    required this.fromWeek,
    required this.draft,
    required this.build,
  });

  final BlockWeeks weeks;

  /// Tydzień bloku, od którego zmiana ma obowiązywać na początek.
  final int fromWeek;
  final PyramidDraft draft;

  /// Zgłasza błąd, gdy zmiana jest niemożliwa.
  final WeekChange Function(int fromWeek, PyramidDraft draft) build;

  /// `null` oznacza rezygnację.
  static Future<WeekChange?> show(
    BuildContext context, {
    required BlockWeeks weeks,
    required int fromWeek,
    required PyramidDraft draft,
    required WeekChange Function(int fromWeek, PyramidDraft draft) build,
  }) => Navigator.of(context).push(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => PyramidChangeScreen(
        weeks: weeks,
        fromWeek: fromWeek,
        draft: draft,
        build: build,
      ),
    ),
  );

  @override
  State<PyramidChangeScreen> createState() => _PyramidChangeScreenState();
}

class _PyramidChangeScreenState extends State<PyramidChangeScreen> {
  final _form = GlobalKey<FormState>();
  late PyramidDraft _draft = widget.draft;
  late int _fromWeek = widget.fromWeek.clamp(2, widget.weeks.count);
  String? _error;

  void _save() {
    if (showFormErrors(_form.currentState!)) return;
    try {
      Navigator.of(context).pop(widget.build(_fromWeek, _draft));
    } on ValidationException catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) => DiscardGuard(
    hasChanges: () => '$_draft' != '${widget.draft}',
    message: tr(
      'Ta zmiana nie została jeszcze zapisana.',
      'This change has not been saved yet.',
    ),
    child: Scaffold(
      appBar: FormBar(title: tr('Zmiana w bloku', 'Change within the block')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(screenPadding),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              WeekStepper(
                weeks: widget.weeks,
                fromWeek: _fromWeek,
                onChanged: (week) => setState(() => _fromWeek = week),
              ),
              PyramidRows(
                draft: _draft,
                onChanged: (draft) => setState(() => _draft = draft),
              ),
              if (_error case final error?)
                Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 16),
        child: FilledButton(
          onPressed: _save,
          child: Text(tr('Zapisz', 'Save')),
        ),
      ),
    ),
  );
}
