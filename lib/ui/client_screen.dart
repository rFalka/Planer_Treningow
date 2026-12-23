import 'dart:async';

import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../data/client_repository.dart';
import '../data/plan_repository.dart';
import '../domain/app_settings.dart';
import '../domain/assistant_signals.dart';
import '../domain/client.dart';
import '../domain/completed_workout.dart';
import '../domain/endurance_progress.dart';
import '../domain/errors.dart';
import '../domain/exercise.dart';
import '../domain/language.dart';
import '../domain/progress.dart';
import '../domain/skipped_workout.dart';
import '../domain/test_prediction.dart';
import '../domain/week_results.dart';
import '../domain/training_plan.dart';
import 'editor/name_dialog.dart';
import 'endurance_progress_screen.dart';
import 'exercise_progress_screen.dart';
import 'heart_rate_analysis_screen.dart';
import 'heart_rate_screen.dart';
import 'settings_controller.dart';
import 'theme.dart';
import 'widgets/completed_workout_card.dart';
import 'widgets/confirm_dialog.dart';
import 'widgets/endurance_view.dart';
import 'widgets/grouped_card.dart';
import 'widgets/large_title_bar.dart';
import 'widgets/progress_views.dart';
import 'widgets/segmented_pills.dart';
import 'widgets/signal_card.dart';
import 'widgets/tile_description.dart';
import 'widgets/week_header.dart';

/// Wyniki jednego podopiecznego: tygodnie z komentarzami i powodami, postępy
/// w ćwiczeniach i masa ciała, jeśli ją przysyła. Tylko do czytania.
class ClientScreen extends StatefulWidget {
  const ClientScreen({
    super.key,
    required this.client,
    required this.clients,
    required this.plans,
  });

  final Client client;
  final ClientRepository clients;

  /// Plany trenera; z dat testu w planach podopiecznego powstaje prognoza.
  final PlanRepository plans;

  static Route<void> route(
    Client client, {
    required ClientRepository clients,
    required PlanRepository plans,
  }) => MaterialPageRoute(
    builder: (_) =>
        ClientScreen(client: client, clients: clients, plans: plans),
  );

  @override
  State<ClientScreen> createState() => _ClientScreenState();
}

class _ClientScreenState extends State<ClientScreen> {
  late Client _client = widget.client;
  late final _history = TrainingHistory(_client.workouts);
  late final _endurance = EnduranceHistory(_client.workouts);
  int _view = 0;

  void _show(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _save(Client client) async {
    await widget.clients.save(client);
    if (mounted) setState(() => _client = client);
  }

  Future<void> _rename() async {
    final result = await showNameDialog(
      context,
      title: tr('Zmień nazwę', 'Rename'),
      nameHint: tr('np. Anna Nowak', 'e.g. Anna Nowak'),
      name: _client.name,
    );
    if (result == null) return;
    try {
      await _save(_client.renamed(result.name));
    } on AppException catch (error) {
      if (mounted) _show(error.message);
    }
  }

  /// Strefy podopiecznego: z jego wiadomości albo wpisane przez trenera.
  Route<void> _zonesRoute() => HeartRateScreen.route(
    zones: _client.heartRateZones,
    owner: _client.name,
    onSave: (zones) => _save(_client.withHeartRateZones(zones)),
  );

  void _openHeartRate(EnduranceEntry entry) => unawaited(
    Navigator.of(context).push(
      HeartRateAnalysisScreen.route(
        entry,
        history: _endurance,
        zones: (read: () => _client.heartRateZones, edit: _zonesRoute),
      ),
    ),
  );

  Future<void> _delete() async {
    final confirmed = await confirm(
      context,
      title: tr('Usunąć podopiecznego?', 'Delete the client?'),
      message: tr(
        '${_client.name} i wszystkie przysłane wyniki znikną z tej '
            'aplikacji. U podopiecznego nic się nie zmieni.',
        '${_client.name} and all the results you received will disappear '
            'from this app. Nothing changes for the client.',
      ),
      action: tr('Usuń', 'Delete'),
      cancel: tr('Anuluj', 'Cancel'),
    );
    if (!confirmed) return;
    try {
      await widget.clients.delete(_client);
    } on AppException catch (error) {
      if (mounted) _show(error.message);
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  void _openLog(ExerciseLog log) {
    if (log.exercise case final EnduranceExercise exercise) {
      return _openSeries(_endurance.seriesOf(exercise));
    }
    unawaited(_openExercise(_history.exerciseNamed(log.exerciseName)));
  }

  void _openSeries(EnduranceSeries? series) {
    if (series == null) return;
    unawaited(
      Navigator.of(context).push(
        EnduranceProgressScreen.route(series, onHeartRate: _openHeartRate),
      ),
    );
  }

  Future<void> _openExercise(ExerciseSummary? summary) async {
    if (summary == null) return;
    final settings =
        SettingsScope.maybeOf(context)?.current ?? const AppSettings();
    final assigned = {
      for (final workout in _client.workouts) ?workout.origin?.planId,
    };
    TestOutlook? outlook;
    try {
      outlook = TestOutlook.find(
        summary.name,
        [
          for (final TrainingPlan plan in await widget.plans.loadAll())
            if (assigned.contains(plan.id)) plan,
        ],
        _history,
        settings.experimentalModel,
        clock.now(),
      );
    } on AppException {
      // Bez planów ekran ćwiczenia działa, tylko bez prognozy na test.
    }
    if (!mounted) return;
    await Navigator.of(context)
        .push(ExerciseProgressScreen.route(summary, outlook: outlook));
  }

  @override
  Widget build(BuildContext context) {
    final weights = _history.bodyWeights;
    final views = [
      (
        tr('Tygodnie', 'Weeks'),
        _WeekList(
          weeks: _client.weeks,
          history: _history,
          onExercise: _openLog,
          onHeartRate: _openHeartRate,
        ),
      ),
      (
        tr('Ćwiczenia', 'Exercises'),
        ExerciseSummaryList(
          exercises: _history.exercises,
          onOpen: _openExercise,
        ),
      ),
      // Tych widoków podopieczny może nie mieć czym wypełnić.
      if (!_endurance.isEmpty)
        (
          tr('Wytrzymałość', 'Endurance'),
          EnduranceView(
            history: _endurance,
            onOpen: _openSeries,
            showsLoad: true,
            zones: _client.heartRateZones,
          ),
        ),
      if (weights.isNotEmpty)
        (tr('Masa ciała', 'Body weight'), BodyWeightView(weights)),
    ];
    return Scaffold(
      appBar: LargeTitleBar(
        title: _client.name,
        actions: [
          PopupMenuButton<VoidCallback>(
            tooltip: tr('Więcej', 'More'),
            icon: const Icon(Icons.more_horiz_rounded),
            onSelected: (action) => action(),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: _rename,
                child: Text(tr('Zmień nazwę', 'Rename')),
              ),
              PopupMenuItem(
                value: () => Navigator.of(context).push(_zonesRoute()),
                child: Text(tr('Strefy tętna', 'Heart rate zones')),
              ),
              PopupMenuItem(value: _delete, child: Text(tr('Usuń', 'Delete'))),
            ],
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(58),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              screenPadding,
              8,
              screenPadding,
              4,
            ),
            child: SegmentedPills(
              labels: [for (final (label, _) in views) label],
              selected: _view,
              onSelected: (view) => setState(() => _view = view),
            ),
          ),
        ),
      ),
      body: views[_view].$2,
    );
  }
}

/// Tygodnie od najnowszego, a nad nimi sygnały z ostatniego.
class _WeekList extends StatefulWidget {
  const _WeekList({
    required this.weeks,
    required this.history,
    required this.onExercise,
    required this.onHeartRate,
  });

  final List<WeekResults> weeks;
  final TrainingHistory history;
  final ValueChanged<ExerciseLog> onExercise;
  final ValueChanged<EnduranceEntry> onHeartRate;

  @override
  State<_WeekList> createState() => _WeekListState();
}

class _WeekListState extends State<_WeekList> {
  /// Sygnały z ostatniego tygodnia, policzone raz, bo przeglądają całą
  /// historię.
  List<AssistantSignal> _signals = const [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final settings =
        SettingsScope.maybeOf(context)?.current ?? const AppSettings();
    _signals = settings.showsSignals && widget.weeks.isNotEmpty
        ? SignalFinder(
            reserveCorrection: settings.reserveCorrection,
            reader: SignalReader.trainer,
          ).afterAll(widget.weeks.first.done, widget.history)
        : const [];
  }

  @override
  Widget build(BuildContext context) => ListView.builder(
    padding: progressListPadding,
    itemCount: widget.weeks.length + 1,
    itemBuilder: (_, index) =>
        index == 0 ? _signalCards() : _week(widget.weeks[index - 1]),
  );

  Widget _signalCards() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final kind in SignalKind.values)
        if ([
              for (final signal in _signals)
                if (signal.kind == kind) signal,
            ]
            case final ofKind when ofKind.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SignalCard(ofKind, isReadOnly: true),
          ),
    ],
  );

  Widget _week(WeekResults week) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      WeekHeader(week),
      for (final workout in week.done)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: CompletedWorkoutCard(
            workout,
            onExercise: widget.onExercise,
            onHeartRate: widget.onHeartRate,
          ),
        ),
      if (week.skipped.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GroupedCard(
            children: [
              for (final skipped in week.skipped) _skippedTile(skipped),
            ],
          ),
        ),
    ],
  );

  static Widget _skippedTile(SkippedWorkout skipped) => ListTile(
    leading: const Icon(Icons.event_busy_rounded),
    title: Text(skipped.workoutName),
    subtitle: TileDescription(
      [tr('Nie zrobiony', 'Not done'), ?skipped.reason?.inSentence].join(' · '),
    ),
  );
}
