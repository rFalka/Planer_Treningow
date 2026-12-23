import 'dart:async';

import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../data/backup.dart';
import '../data/client_repository.dart';
import '../data/history_repository.dart';
import '../data/plan_repository.dart';
import '../domain/completed_workout.dart';
import '../domain/errors.dart';
import '../domain/language.dart';
import '../domain/training_plan.dart';
import 'browser.dart';
import 'settings_controller.dart';
import 'settings_screen.dart';
import 'editor/name_dialog.dart';
import 'file_exchange.dart';
import 'formatting.dart';
import 'paste_code_screen.dart';
import 'results_outbox.dart';
import 'send_results_screen.dart';
import 'share_plan_screen.dart';
import 'text_sharing.dart';
import 'editor/plan_editor_screen.dart';
import 'sample_plan_screen.dart';
import 'theme.dart';
import 'widgets/async_content.dart';
import 'widgets/circle_button.dart';
import 'widgets/confirm_dialog.dart';
import 'widgets/damage_notice.dart';
import 'widgets/day_builder.dart';
import 'widgets/grouped_card.dart';
import 'widgets/install_hint.dart';
import 'widgets/large_title_bar.dart';
import 'widgets/lighter_week_note.dart';
import 'widgets/plan_week_card.dart';
import 'widgets/test_card.dart';
import 'widgets/week_ready_card.dart';
import 'widgets/workout_cards.dart';
import 'widgets/tile_description.dart';

/// Wersja wpisywana przez pipeline wydania (--dart-define=APP_VERSION).
const _appVersion = String.fromEnvironment('APP_VERSION', defaultValue: 'dev');

/// Własne plany użytkownika, a pod nimi przykładowe.
class WorkoutsTab extends StatefulWidget {
  const WorkoutsTab({
    super.key,
    required this.plans,
    required this.samples,
    required this.history,
    required this.clients,
    required this.files,
    required this.sharing,
  });

  final EditablePlanRepository plans;
  final PlanRepository samples;
  final HistoryRepository history;
  final ClientRepository clients;
  final FileExchange files;
  final TextSharing sharing;

  @override
  State<WorkoutsTab> createState() => _WorkoutsTabState();
}

class _WorkoutsTabState extends State<WorkoutsTab> {
  /// Zwiększenie numeru wczytuje własne plany od nowa.
  int _version = 0;
  bool _installHint = showsInstallHint;

  /// Ukończone treningi; `null`, dopóki się nie wczytają albo gdy się nie da.
  /// Bez nich lista działa, tylko bez znaczników i bez pytania o opuszczone
  /// tygodnie.
  List<CompletedWorkout>? _history;
  late final StreamSubscription<void> _changes;

  @override
  void initState() {
    super.initState();
    // Zakładka zostaje pod ekranem treningu, więc po jego zapisaniu lista
    // musi się odświeżyć.
    _changes = widget.history.changes.listen((_) => _loadHistory());
    _loadHistory();
  }

  @override
  void dispose() {
    unawaited(_changes.cancel());
    super.dispose();
  }

  void _loadHistory() {
    widget.history.loadAll().then((workouts) {
      if (!mounted) return;
      setState(() => _history = workouts);
      unawaited(_startPlans(workouts));
    }, onError: (Object _) {});
  }

  /// Plan bez wybranego początku zaczyna się w tygodniu pierwszego treningu.
  Future<void> _startPlans(List<CompletedWorkout> history) async {
    final now = clock.now();
    var isAnyStarted = false;
    try {
      for (final plan in await widget.plans.loadAll()) {
        final started = plan.startedBy(history, now);
        if (identical(started, plan)) continue;
        await widget.plans.save(started);
        isAnyStarted = true;
      }
    } on AppException {
      // O błędzie odczytu mówi sama lista, a nieudany zapis powtórzy się po
      // następnym treningu albo po ponownym otwarciu zakładki.
    }
    if (isAnyStarted && mounted) setState(() => _version++);
  }

  /// Zmiana początku planu z menu.
  Future<void> _changeStart(TrainingPlan plan) async {
    final changed = await choosePlanStart(context, plan, clock.now());
    if (changed != null) await _change(() => widget.plans.save(changed));
  }

  static String _newId() => 'plan-${clock.now().microsecondsSinceEpoch}';

  Future<void> _create() async {
    final result = await showNameDialog(
      context,
      title: tr('Nowy plan', 'New plan'),
      nameHint: tr('np. OHP + podciąganie', 'e.g. OHP + pull-ups'),
      descriptionHint: tr('np. Blok 1, 6 tygodni', 'e.g. Block 1, 6 weeks'),
    );
    if (result == null) return;
    final plan = TrainingPlan(
      id: _newId(),
      name: result.name,
      description: result.description,
    );
    if (await _change(() => widget.plans.save(plan))) await _edit(plan);
  }

  Future<void> _edit(TrainingPlan plan) async {
    final List<TrainingPlan> others;
    try {
      others = [
        ...await widget.plans.loadAll(),
        ...await widget.samples.loadAll(),
      ]..removeWhere((other) => other.id == plan.id);
    } on AppException catch (error) {
      _showMessage(error.message);
      return;
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlanEditorScreen(
          plan: plan,
          otherPlans: others,
          repository: widget.plans,
        ),
      ),
    );
    if (mounted) setState(() => _version++);
  }

  Future<void> _copy(TrainingPlan plan, {required String name}) async {
    final copy = plan.ownCopy(id: _newId(), name: name);
    if (await _change(() => widget.plans.save(copy))) {
      _showMessage(
        tr('Dodano do Twoich planów: $name', 'Added to your plans: $name'),
      );
    }
  }

  Future<void> _delete(TrainingPlan plan) async {
    final confirmed = await confirm(
      context,
      title: tr('Usunąć plan?', 'Delete the plan?'),
      message: tr(
        '„${plan.name}” zniknie na stałe. '
            'Historia ukończonych treningów zostanie.',
        '“${plan.name}” will be gone for good. The history of '
            'finished workouts will stay.',
      ),
      action: tr('Usuń', 'Delete'),
      cancel: tr('Anuluj', 'Cancel'),
    );
    if (confirmed) await _change(() => widget.plans.delete(plan));
  }

  Future<void> _share(TrainingPlan plan) async {
    if (plan.workouts.isEmpty) {
      _showMessage(
        tr(
          'Plan nie ma jeszcze treningów. Dodaj je przed wysłaniem.',
          'The plan has no workouts yet. Add some before you send it.',
        ),
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SharePlanScreen(plan: plan, sharing: widget.sharing),
      ),
    );
  }

  Future<void> _paste() async {
    final name = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => PasteCodeScreen(
          plans: widget.plans,
          clients: widget.clients,
          sharing: widget.sharing,
        ),
      ),
    );
    if (name == null || !mounted) return;
    setState(() => _version++);
    _showMessage(
      tr(
        'Plan „$name” jest w Twoich planach.',
        'The plan “$name” is now in your plans.',
      ),
    );
  }

  /// Wykonuje zmianę i odświeża listę. Zwraca, czy się udało.
  Future<bool> _change(Future<void> Function() action) async {
    try {
      await action();
      if (mounted) setState(() => _version++);
      return mounted;
    } on AppException catch (error) {
      _showMessage(error.message);
      return false;
    }
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(
          backup: BackupService(
            plans: widget.plans,
            history: widget.history,
            clients: widget.clients,
          ),
          files: widget.files,
        ),
      ),
    );
    // Wczytana kopia mogła dodać plany.
    if (mounted) setState(() => _version++);
  }

  /// Wyniki z planu trenera [planId], także przed końcem tygodnia i po
  /// wysłaniu, gdyby wiadomość nie dotarła.
  void _sendResults(String planId) {
    final outbox = OutboxScope.maybeOf(context);
    if (outbox == null) return;
    Navigator.of(context).push(SendResultsScreen.route(outbox, planId: planId));
  }

  Future<void> _openSample(TrainingPlan plan) async {
    final wantsCopy = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SamplePlanScreen(plan: plan, history: widget.history),
      ),
    );
    if (wantsCopy ?? false) await _copy(plan, name: plan.name);
  }

  @override
  Widget build(BuildContext context) => DayBuilder(builder: _build);

  Widget _build(BuildContext context, DateTime now) {
    return Scaffold(
      appBar: LargeTitleBar(
        title: tr('Treningi', 'Workouts'),
        canGoBack: false,
        actions: [
          CircleButton(
            icon: Icons.settings_outlined,
            tooltip: tr('Ustawienia', 'Settings'),
            onPressed: _openSettings,
          ),
          CircleButton(
            icon: Icons.move_to_inbox_rounded,
            tooltip: tr('Wklej kod', 'Paste a code'),
            onPressed: _paste,
          ),
          CircleButton(
            icon: Icons.add_rounded,
            tooltip: tr('Nowy plan', 'New plan'),
            color: Theme.of(context).colorScheme.tertiary,
            onPressed: _create,
          ),
        ],
      ),
      // Każda część wczytuje się osobno, żeby błąd odczytu własnych planów
      // nie zablokował pozostałych treningów.
      body: ListView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 4, screenPadding, 24),
        children: [
          if (_installHint) InstallHint(onHide: _hideInstallHint),
          // Nowy numer wczytuje wyniki od nowa po zmianie planów.
          if (OutboxScope.maybeOf(context) case final outbox?)
            WeekReadyCards(
              key: ValueKey('wyniki-$_version'),
              outbox: outbox,
              now: now,
            ),
          ?_lighterWeek(context, now),
          DamageNotice(
            key: ValueKey(_version),
            source: widget.plans,
            describe: (count) => countOf(
              count,
              tr('plan', 'plan'),
              tr('plany', 'plans'),
              tr('planów', 'plans'),
            ),
          ),
          AsyncContent<List<TrainingPlan>>(
            version: _version,
            load: widget.plans.loadAll,
            builder: (_, plans) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (plans.isEmpty) _NoPlans(onCreate: _create, onPaste: _paste),
                for (final plan in plans) _ownPlan(plan, now),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _SectionTitle(tr('Przykładowe plany', 'Sample plans')),
          AsyncContent<List<TrainingPlan>>(
            // Nazwy i opisy przykładów zależą od języka.
            version: currentLanguage.index,
            load: widget.samples.loadAll,
            builder: (_, plans) => GroupedCard(
              children: [
                for (final plan in plans)
                  ListTile(
                    title: Text(plan.name),
                    subtitle: plan.description.isEmpty
                        ? null
                        : TileDescription(plan.description),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _openSample(plan),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            tr('Wersja $_appVersion', 'Version $_appVersion'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  void _hideInstallHint() {
    dismissInstallHint();
    setState(() => _installHint = false);
  }

  /// Informacja o lżejszym tygodniu, gdy trwa.
  Widget? _lighterWeek(BuildContext context, DateTime now) {
    final controller = SettingsScope.maybeOf(context);
    final settings = controller?.current;
    if (settings == null || !settings.isLighterWeek(now)) return null;
    return LighterWeekNote(
      until: settings.lighterWeekUntil!,
      onEnd: () => unawaited(
        controller!
            .change(settings.withLighterWeekFrom(null))
            .catchError((_) {}),
      ),
    );
  }

  Widget _ownPlan(TrainingPlan plan, DateTime now) => Padding(
    key: ValueKey(plan.id),
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: _SectionTitle(plan.name, _describe(plan))),
            // Planu od trenera się nie zmienia: nowa wersja przychodzi
            // w kodzie, a do zmian służy własna kopia.
            if (!plan.isFromTrainer)
              Tooltip(
                message: tr('Edytuj: ${plan.name}', 'Edit: ${plan.name}'),
                child: TextButton(
                  onPressed: () => _edit(plan),
                  child: Text(tr('Edytuj', 'Edit')),
                ),
              ),
            PopupMenuButton<VoidCallback>(
              tooltip: tr('Więcej: ${plan.name}', 'More: ${plan.name}'),
              icon: const Icon(Icons.more_horiz_rounded),
              onSelected: (action) => action(),
              itemBuilder: (_) => [
                if (plan.source case final source?) ...[
                  PopupMenuItem(
                    value: () => _sendResults(source.originId),
                    child: Text(
                      tr('Wyślij wyniki trenerowi', 'Send results to coach'),
                    ),
                  ),
                  PopupMenuItem(
                    value: () => _copy(
                      plan,
                      name: tr(
                        '${plan.name} (moja kopia)',
                        '${plan.name} (my copy)',
                      ),
                    ),
                    child: Text(tr('Zrób własną kopię', 'Make my own copy')),
                  ),
                ] else ...[
                  PopupMenuItem(
                    value: () => _share(plan),
                    child: Text(tr('Udostępnij', 'Share')),
                  ),
                  PopupMenuItem(
                    value: () => _copy(
                      plan,
                      name: tr('${plan.name} (kopia)', '${plan.name} (copy)'),
                    ),
                    child: Text(tr('Powiel', 'Duplicate')),
                  ),
                ],
                if (plan.hasWeeks)
                  PopupMenuItem(
                    value: () => _changeStart(plan),
                    child: Text(tr('Zmień początek planu', 'Change the start')),
                  ),
                PopupMenuItem(
                  value: () => _delete(plan),
                  child: Text(tr('Usuń', 'Delete')),
                ),
              ],
            ),
          ],
        ),
        if (plan.hasWeeks && plan.workouts.isNotEmpty)
          PlanWeekCard(
            plan: plan,
            history: _history,
            now: now,
            onChanged: (changed) =>
                unawaited(_change(() => widget.plans.save(changed))),
          ),
        if (plan.nextTestAt(now) case final test?)
          TestCard(plan: plan, test: test, history: widget.history),
        WorkoutCards(
          plan: plan,
          history: widget.history,
          now: now,
          done: _history ?? const [],
        ),
      ],
    ),
  );
}

/// Opis planu, a przy planie od trenera także, od kogo i z kiedy jest.
String _describe(TrainingPlan plan) => [
  if (plan.source case final source?)
    [
      if (source.author.isNotEmpty)
        tr('od ${source.author}', 'from ${source.author}'),
      tr(
        'wersja z ${formatShortDate(source.sharedAt)}',
        'version from ${formatShortDate(source.sharedAt)}',
      ),
    ].join(' · '),
  if (plan.description.isNotEmpty) plan.description,
].join('\n');

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, [this.description = '']);

  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 10, 0, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(color: muted),
          ),
          if (description.isNotEmpty)
            Text(
              description,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
        ],
      ),
    );
  }
}

/// Zachęta na początek, gdy nie ma jeszcze własnych planów.
class _NoPlans extends StatelessWidget {
  const _NoPlans({required this.onCreate, required this.onPaste});

  final VoidCallback onCreate;
  final VoidCallback onPaste;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Text(
              tr('Zacznij od planu', 'Start with a plan'),
              style: theme.textTheme.headlineSmall,
            ),
            Text(
              tr(
                'Wpisz własny plan, skopiuj przykładowy albo dodaj plan '
                    'od trenera z kodu.',
                'Write your own plan, copy a sample or add a plan from '
                    'your coach with a code.',
              ),
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add_rounded),
              label: Text(tr('Utwórz plan', 'Create a plan')),
            ),
            OutlinedButton.icon(
              onPressed: onPaste,
              icon: const Icon(Icons.move_to_inbox_rounded),
              label: Text(
                tr('Mam kod od trenera', 'I have a code from my coach'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
