import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../data/plan_repository.dart';
import '../data/plan_share.dart';
import '../domain/errors.dart';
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
        'Nie ma dostępu do schowka. Przytrzymaj to pole i wybierz „Wklej”.',
      );
      return;
    }
    if (text == null || text.trim().isEmpty) {
      _showError('Schowek jest pusty. Skopiuj najpierw wiadomość od trenera.');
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
      appBar: const LargeTitleBar(title: 'Plan z kodu'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 4, screenPadding, 24),
        children: [
          Text(
            'Wklej wiadomość od trenera z kodem planu.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            onPressed: _paste,
            style: FilledButton.styleFrom(minimumSize: const Size(64, 52)),
            icon: const Icon(Icons.content_paste_rounded),
            label: const Text('Wklej ze schowka'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _text,
            minLines: 3,
            maxLines: 6,
            decoration: InputDecoration(
              labelText: 'Wiadomość z kodem',
              hintText: 'Plan treningowy „…” PLANER1.…',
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
                  PlanImportKind.added => 'Dodaj plan',
                  PlanImportKind.updated => 'Zaktualizuj plan',
                  PlanImportKind.same => 'Masz już ten plan',
                  PlanImportKind.older => 'Zastąp starszą wersją',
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
      PlanImportKind.updated =>
        'Masz już ten plan (wersja z ${formatDateTime(previous!)}). '
            'Nowa wersja go zastąpi, a historia treningów zostanie.',
      PlanImportKind.same => 'Ta wersja planu jest już w aplikacji.',
      PlanImportKind.older =>
        'Masz nowszą wersję tego planu (z ${formatDateTime(previous!)}). '
            'Ten kod jest starszy.',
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
                if (source.author.isNotEmpty) 'od ${source.author}',
                'udostępniony ${formatDateTime(source.sharedAt)}',
              ].join(' · '),
              style: muted,
            ),
            if (plan.description.isNotEmpty)
              Text(plan.description, style: muted),
            const SizedBox(height: 8),
            for (final workout in plan.workouts)
              Text(
                '${workout.name} · '
                '${countOf(workout.steps.length, 'ćwiczenie', 'ćwiczenia', 'ćwiczeń')}',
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
