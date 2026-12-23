import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../data/client_repository.dart';
import '../data/plan_repository.dart';
import '../data/plan_share.dart';
import '../data/results_share.dart';
import '../data/share_code.dart';
import '../domain/client.dart';
import '../domain/errors.dart';
import '../domain/identifier.dart';
import '../domain/language.dart';
import '../domain/week_results.dart';
import 'client_screen.dart';
import 'formatting.dart';
import 'settings_controller.dart';
import 'text_sharing.dart';
import 'theme.dart';
import 'widgets/large_title_bar.dart';
import 'widgets/week_header.dart';

/// Wklejanie wiadomości z kodem: planu od trenera albo wyników od
/// podopiecznego. Ekran sam rozpoznaje, co to jest, i pokazuje podgląd.
///
/// Po dodaniu planu zamyka się jego nazwą, a po dodaniu wyników otwiera
/// podopiecznego.
class PasteCodeScreen extends StatefulWidget {
  const PasteCodeScreen({
    super.key,
    required this.plans,
    required this.clients,
    required this.sharing,
  });

  final EditablePlanRepository plans;
  final ClientRepository clients;
  final TextSharing sharing;

  @override
  State<PasteCodeScreen> createState() => _PasteCodeScreenState();
}

class _PasteCodeScreenState extends State<PasteCodeScreen> {
  final _text = TextEditingController();

  /// Wynik odczytu wklejonego tekstu: plan, wyniki albo komunikat.
  PlanImport? _plan;
  ReportImport? _results;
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
          'Schowek jest pusty. Skopiuj najpierw wiadomość z kodem.',
          'The clipboard is empty. First copy the message with the code.',
        ),
      );
      return;
    }
    if (!mounted) return;
    _text.text = text;
    await _read();
  }

  void _showError(String message) => _setState(error: message);

  void _setState({PlanImport? plan, ReportImport? results, String? error}) {
    if (!mounted) return;
    setState(() {
      _plan = plan;
      _results = results;
      _error = error;
      _isSaving = false;
    });
  }

  Future<void> _read() async {
    final text = _text.text;
    if (text.trim().isEmpty) return _setState();
    try {
      final (plan, results) = await _decode(text);
      if (_text.text == text) _setState(plan: plan, results: results);
    } on AppException catch (error) {
      if (_text.text == text) _setState(error: error.message);
    }
  }

  Future<(PlanImport?, ReportImport?)> _decode(String text) async {
    final hasPlan = const PlanCode().isIn(text);
    final hasResults = const ResultsCode().isIn(text);
    if (hasPlan && hasResults) throw ShareCode.severalCodes;
    if (hasResults) {
      final report = const ResultsCode().decode(text);
      final clients = await widget.clients.loadAll();
      return (
        null,
        ReportImport.of(report, clients: clients, newId: randomIdentifier()),
      );
    }
    if (!hasPlan) {
      throw StorageException(
        tr(
          'W tym tekście nie ma kodu. Wklej całą wiadomość.',
          'There is no code in this text. Paste the whole message.',
        ),
      );
    }
    final shared = decodePlanCode(text);
    return (
      PlanImport.of(
        shared,
        ownPlans: await widget.plans.loadAll(),
        newId: 'plan-${clock.now().microsecondsSinceEpoch}',
      ),
      null,
    );
  }

  Future<void> _savePlan(PlanImport import) async {
    setState(() => _isSaving = true);
    try {
      await widget.plans.save(import.plan);
    } on AppException catch (error) {
      return _setState(error: error.message);
    }
    if (mounted) Navigator.of(context).pop(import.plan.name);
  }

  /// Zapisuje wyniki u podopiecznego [client] albo, przy `null`, jako nową
  /// osobę, i ją otwiera.
  Future<void> _saveResults(ReportImport import, Client? client) async {
    setState(() => _isSaving = true);
    final saved = import.resultFor(client);
    final settings = SettingsScope.maybeOf(context);
    try {
      await widget.clients.save(saved);
    } on AppException catch (error) {
      return _setState(error: error.message);
    }
    try {
      await settings?.change(settings.current.withShowsClients(true));
    } on AppException {
      // Wyniki są zapisane, a zakładkę da się włączyć w ustawieniach.
    }
    _open(saved);
  }

  void _open(Client client) {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      ClientScreen.route(client, clients: widget.clients, plans: widget.plans),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final buttons = [
      if (_plan case final plan?) _planButton(plan),
      if (_results case final results?) ..._resultButtons(results),
    ];
    return Scaffold(
      appBar: LargeTitleBar(title: tr('Wklej kod', 'Paste a code')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 4, screenPadding, 24),
        children: [
          Text(
            tr(
              'Wklej całą wiadomość z planem od trenera albo z wynikami '
                  'podopiecznego.',
              'Paste the whole message with a plan from your coach or with '
                  'your client’s results.',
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
          if (_plan case final plan?) ...[
            const SizedBox(height: 16),
            _PlanPreview(plan),
          ],
          if (_results case final results?) ...[
            const SizedBox(height: 16),
            _ResultsPreview(results),
          ],
        ],
      ),
      bottomNavigationBar: buttons.isEmpty
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(screenPadding),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 10,
                children: buttons,
              ),
            ),
    );
  }

  static final _buttonStyle = FilledButton.styleFrom(
    minimumSize: const Size(64, 56),
  );

  Widget _planButton(PlanImport import) => FilledButton(
    onPressed: _isSaving || import.kind == PlanImportKind.same
        ? null
        : () => _savePlan(import),
    style: _buttonStyle,
    child: Text(switch (import.kind) {
      PlanImportKind.added => tr('Dodaj plan', 'Add plan'),
      PlanImportKind.updated => tr('Zaktualizuj plan', 'Update plan'),
      PlanImportKind.same => tr(
        'Masz już ten plan',
        'You already have this plan',
      ),
      PlanImportKind.older => tr(
        'Zastąp starszą wersją',
        'Replace with the older version',
      ),
    }),
  );

  List<Widget> _resultButtons(ReportImport import) {
    VoidCallback? saveTo(Client? client) =>
        _isSaving ? null : () => _saveResults(import, client);
    if (import.known case final client?) {
      return [
        FilledButton(
          onPressed: import.isKnown ? () => _open(client) : saveTo(client),
          style: _buttonStyle,
          child: Text(
            import.isKnown
                ? tr('Zobacz wyniki', 'See the results')
                : tr('Dodaj wyniki', 'Add the results'),
          ),
        ),
      ];
    }
    return [
      for (final client in import.namesakes)
        FilledButton(
          onPressed: saveTo(client),
          style: _buttonStyle,
          child: Text(tr('Dodaj do: ${client.name}', 'Add to: ${client.name}')),
        ),
      if (import.namesakes.isEmpty)
        FilledButton(
          onPressed: saveTo(null),
          style: _buttonStyle,
          child: Text(tr('Dodaj podopiecznego', 'Add the client')),
        )
      else
        FilledButton.tonal(
          onPressed: saveTo(null),
          style: _buttonStyle,
          child: Text(tr('To inna osoba', 'This is someone else')),
        ),
    ];
  }
}

/// Od kogo są wyniki, z jakich tygodni, z komentarzami i powodami.
class _ResultsPreview extends StatelessWidget {
  const _ResultsPreview(this.import);

  final ReportImport import;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final report = import.report;
    final known = import.known;
    final note = known == null
        ? import.namesakes.isEmpty
              ? null
              : tr(
                  'Masz już osobę o tej nazwie, ale te wyniki są z innego '
                      'telefonu albo przeglądarki. Czy to ta sama osoba?',
                  'You already have a client with this name, but these results '
                      'come from another phone or browser. Is it the same '
                      'person?',
                )
        : import.isKnown
        ? tr('Masz już te wyniki.', 'You already have these results.')
        : switch (known.countNewIn(report.workouts)) {
            0 => tr(
              'Bez nowych treningów: zmieniły się komentarze, powody albo '
                  'tętno.',
              'No new workouts: comments, reasons or heart rate have changed.',
            ),
            final count => tr(
              'Nowe treningi: $count.',
              'New workouts: $count.',
            ),
          };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Text(known?.name ?? report.name, style: theme.textTheme.titleLarge),
            Text(
              tr(
                'Wysłane ${formatDateTime(report.sentAt)}',
                'Sent ${formatDateTime(report.sentAt)}',
              ),
              style: muted,
            ),
            for (final week in report.weeks) ...[
              const SizedBox(height: 8),
              Text(
                '${formatWeek(week.week)} · ${describeAttendance([week])}',
                style: theme.textTheme.titleMedium,
              ),
              for (final line in _details(week)) Text(line, style: muted),
            ],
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

  /// Komentarze i powody, od których trener zwykle zaczyna.
  static List<String> _details(WeekResults week) => [
    for (final workout in week.done)
      if (workout.comment.isNotEmpty)
        tr(
          '${workout.workoutName}: „${workout.comment}”',
          '${workout.workoutName}: “${workout.comment}”',
        ),
    for (final skipped in week.skipped)
      [
        tr(
          '${skipped.workoutName}: nie zrobiony',
          '${skipped.workoutName}: not done',
        ),
        ?skipped.reason?.inSentence,
      ].join(', '),
  ];
}

/// Co zawiera plan z kodu i co stanie się po jego dodaniu.
class _PlanPreview extends StatelessWidget {
  const _PlanPreview(this.import);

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
            if (plan.hasWeeks)
              for (final (index, block) in plan.blocks.indexed)
                Text(
                  tr(
                    '${plan.weeksLabel(index)} · ${plan.blockName(index)} · '
                        '${countOf(block.workouts.length, 'trening', 'treningi', 'treningów')}',
                    '${plan.weeksLabel(index)} · ${plan.blockName(index)} · '
                        '${countOf(block.workouts.length, 'workout', 'workouts', 'workouts')}',
                  ),
                  style: theme.textTheme.bodyLarge,
                )
            else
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
