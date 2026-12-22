import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../data/plan_repository.dart';
import '../data/plan_share.dart';
import '../domain/errors.dart';
import '../domain/language.dart';
import 'formatting.dart';
import 'text_sharing.dart';
import 'theme.dart';
import 'widgets/large_title_bar.dart';

/// Dodawanie planu z kodu od trenera: wklejenie wiadomości, podgląd planu
/// i zapis albo aktualizacja wcześniejszej wersji.
///
/// Zamyka się nazwą dodanego planu, a bez zmian wartością `null`.
class ImportPlanScreen extends StatefulWidget {
  const ImportPlanScreen({
    super.key,
    required this.plans,
    required this.sharing,
  });

  final EditablePlanRepository plans;
  final TextSharing sharing;

  @override
  State<ImportPlanScreen> createState() => _ImportPlanScreenState();
}

class _ImportPlanScreenState extends State<ImportPlanScreen> {
  final _text = TextEditingController();

  /// Wynik odczytu wklejonego tekstu: plan do dodania albo komunikat.
  PlanImport? _import;
  String? _error;
  bool _isSaving = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final String? text;
    try {
      text = await widget.sharing.paste();
    } catch (_) {
      // Przeglądarka pyta o zgodę na schowek i użytkownik mógł odmówić.
      _showError(
        tr(
          'Nie ma dostępu do schowka. Przytrzymaj to pole i wybierz „Wklej”.',
          'No access to the clipboard. Press and hold this field and '
              'choose “Paste”.',
        ),
      );
      return;
    }
    if (text == null || text.trim().isEmpty) {
      _showError(
        tr(
          'Schowek jest pusty. Skopiuj najpierw wiadomość od trenera.',
          'The clipboard is empty. First copy the message from your '
              'coach.',
        ),
      );
      return;
    }
    if (!mounted) return;
    _text.text = text;
    await _read();
  }

  void _showError(String message) {
    if (!mounted) return;
    setState(() {
      _import = null;
      _error = message;
    });
  }

  Future<void> _read() async {
    final text = _text.text;
    if (text.trim().isEmpty) {
      setState(() {
        _import = null;
        _error = null;
      });
      return;
    }
    try {
      final shared = decodePlanCode(text);
      final own = await widget.plans.loadAll();
      final import = PlanImport.of(
        shared,
        ownPlans: own,
        newId: 'plan-${clock.now().microsecondsSinceEpoch}',
      );
      if (!mounted || _text.text != text) return;
      setState(() {
        _import = import;
        _error = null;
      });
    } on AppException catch (error) {
      if (!mounted || _text.text != text) return;
      setState(() {
        _import = null;
        _error = error.message;
      });
    }
  }

  Future<void> _save(PlanImport import) async {
    setState(() => _isSaving = true);
    try {
      await widget.plans.save(import.plan);
    } on AppException catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _error = error.message;
      });
      return;
    }
    if (mounted) Navigator.of(context).pop(import.plan.name);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final import = _import;
    return Scaffold(
      appBar: LargeTitleBar(title: tr('Plan z kodu', 'Plan from a code')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 4, screenPadding, 24),
        children: [
          Text(
            tr(
              'Wklej wiadomość od trenera z kodem planu.',
              'Paste the message from your coach with the plan code.',
            ),
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            onPressed: _paste,
            style: FilledButton.styleFrom(minimumSize: const Size(64, 52)),
            icon: const Icon(Icons.content_paste_rounded),
            label: Text(tr('Wklej ze schowka', 'Paste from clipboard')),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _text,
            minLines: 3,
            maxLines: 6,
            decoration: InputDecoration(
              labelText: tr('Wiadomość z kodem', 'Message with the code'),
              hintText: tr(
                'Plan treningowy „…” PLANER1.…',
                'Training plan “…” PLANER1.…',
              ),
              errorText: _error,
              errorMaxLines: 3,
            ),
            onChanged: (_) => _read(),
          ),
          if (import != null) ...[const SizedBox(height: 16), _Preview(import)],
        ],
      ),
      bottomNavigationBar: import == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(screenPadding),
              child: FilledButton(
                onPressed: _isSaving || import.kind == PlanImportKind.same
                    ? null
                    : () => _save(import),
                style: FilledButton.styleFrom(minimumSize: const Size(64, 56)),
                child: Text(switch (import.kind) {
                  PlanImportKind.added => tr('Dodaj plan', 'Add plan'),
                  PlanImportKind.updated => tr(
                    'Zaktualizuj plan',
                    'Update plan',
                  ),
                  PlanImportKind.same => tr(
                    'Masz już ten plan',
                    'You already have this plan',
                  ),
                  PlanImportKind.older => tr(
                    'Zastąp starszą wersją',
                    'Replace with the older version',
                  ),
                }),
              ),
            ),
    );
  }
}

/// Co zawiera plan z kodu i co stanie się po jego dodaniu.
class _Preview extends StatelessWidget {
  const _Preview(this.import);

  final PlanImport import;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final plan = import.plan;
    final source = import.source;
    final previous = import.existing?.source?.sharedAt;
    final note = switch (import.kind) {
      PlanImportKind.added => null,
      PlanImportKind.updated => tr(
        'Masz już ten plan (wersja z ${formatDateTime(previous!)}). '
            'Nowa wersja go zastąpi, a historia treningów zostanie.',
        'You already have this plan (version from '
            '${formatDateTime(previous)}). The new version will '
            'replace it, and your workout history will stay.',
      ),
      PlanImportKind.same => tr(
        'Ta wersja planu jest już w aplikacji.',
        'This version of the plan is already in the app.',
      ),
      PlanImportKind.older => tr(
        'Masz nowszą wersję tego planu (z ${formatDateTime(previous!)}). '
            'Ten kod jest starszy.',
        'You have a newer version of this plan (from '
            '${formatDateTime(previous)}). This code is older.',
      ),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Text(plan.name, style: theme.textTheme.titleLarge),
            Text(
              [
                if (source.author.isNotEmpty)
                  tr('od ${source.author}', 'from ${source.author}'),
                tr(
                  'udostępniony ${formatDateTime(source.sharedAt)}',
                  'shared ${formatDateTime(source.sharedAt)}',
                ),
              ].join(' · '),
              style: muted,
            ),
            if (plan.description.isNotEmpty)
              Text(plan.description, style: muted),
            const SizedBox(height: 8),
            for (final workout in plan.workouts)
              Text(
                tr(
                  '${workout.name} · '
                      '${countOf(workout.steps.length, 'ćwiczenie', 'ćwiczenia', 'ćwiczeń')}',
                  '${workout.name} · '
                      '${countOf(workout.steps.length, 'exercise', 'exercises', 'exercises')}',
                ),
                style: theme.textTheme.bodyLarge,
              ),
            if (note != null) ...[
              const SizedBox(height: 8),
              Text(
                note,
                style: muted?.copyWith(color: theme.colorScheme.secondary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
