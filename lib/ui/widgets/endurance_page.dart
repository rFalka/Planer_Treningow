import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/endurance_progress.dart';
import '../../domain/endurance_result.dart';
import '../../domain/errors.dart';
import '../../domain/exercise.dart';
import '../../domain/formatting.dart';
import '../../domain/heart_rate_zones.dart';
import '../../domain/intensity_targets.dart';
import '../../domain/language.dart';
import '../../domain/protocol_run.dart';
import '../../domain/workout_session.dart';
import '../formatting.dart';
import '../heart_rate_screen.dart';
import '../protocol_controller.dart';
import '../settings_controller.dart';
import '../theme.dart';
import 'confirm_dialog.dart';
import 'endurance_result_form.dart';
import 'protocol_overview.dart';
import 'protocol_player.dart';
import 'threshold_power_dialog.dart';
import 'tile_description.dart';

/// Trening wytrzymałościowy w trakcie treningu: opis protokołu, przebieg
/// odcinków i na koniec wynik.
class EndurancePage extends StatefulWidget {
  const EndurancePage({
    super.key,
    required this.session,
    required this.stepIndex,
    required this.onChanged,
    this.previous,
  });

  final WorkoutSession session;
  final int stepIndex;

  /// Ostatni wynik tego ćwiczenia na tym samym sprzęcie; `null`, gdy go nie
  /// ma.
  final EnduranceEntry? previous;

  /// Wywoływane po każdej zmianie w [session], żeby ekran ją zapisał.
  final VoidCallback onChanged;

  @override
  State<EndurancePage> createState() => _EndurancePageState();
}

class _EndurancePageState extends State<EndurancePage>
    with AutomaticKeepAliveClientMixin {
  /// Przejście do innego ćwiczenia nie może przerwać odliczania.
  @override
  bool get wantKeepAlive => true;

  final _form = GlobalKey<EnduranceResultFormState>();
  ProtocolController? _controller;

  /// Cofnięty wynik, który wraca do formularza.
  EnduranceResult? _undone;

  WorkoutSession get _session => widget.session;
  int get _index => widget.stepIndex;
  EnduranceExercise get _exercise =>
      _session.workout.steps[_index].exercise as EnduranceExercise;
  ProtocolRun? get _run => _session.runFor(_index);
  EnduranceResult? get _result =>
      _session.resultsFor(_index).firstOrNull as EnduranceResult?;

  @override
  void initState() {
    super.initState();
    // Trening przywrócony po zamknięciu aplikacji od razu dogania czas.
    if (_run case final run? when _result == null) {
      run.advance(clock.now());
      _follow(run);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _follow(ProtocolRun run) {
    _controller?.dispose();
    _controller = ProtocolController(run, onProgress: _progressed);
  }

  void _progressed() {
    if (!mounted) return;
    setState(() {});
    widget.onChanged();
  }

  void _start() {
    _follow(_session.startRun(_index, clock.now()));
    _progressed();
  }

  Future<void> _finishEarly() async {
    final confirmed = await confirm(
      context,
      title: tr('Zakończyć protokół?', 'Finish the protocol?'),
      message: tr(
        'Zapisze się to, co już zrobione.',
        'What you have done so far will be saved.',
      ),
      action: tr('Zakończ', 'Finish'),
      cancel: tr('Wróć', 'Back'),
    );
    if (confirmed && mounted) _controller?.finish();
  }

  Future<void> _restart() async {
    if (_run?.laps.isNotEmpty ?? false) {
      final confirmed = await confirm(
        context,
        title: tr('Zacząć od nowa?', 'Start again?'),
        message: tr(
          'Zrobione odcinki znikną.',
          'The intervals you have done will be lost.',
        ),
        action: tr('Od nowa', 'Start again'),
        cancel: tr('Wróć', 'Back'),
      );
      if (!confirmed || !mounted) return;
    }
    _session.discardRun(_index);
    _controller?.dispose();
    _controller = null;
    _undone = null;
    _progressed();
  }

  void _save(EnduranceResult result) {
    _session.logSet(_index, result);
    _undone = null;
    _progressed();
  }

  void _undo() {
    _undone = _session.undoLastSet(_index) as EnduranceResult;
    _progressed();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final run = _run;
    final result = _result;
    final isRunning = run != null && !run.isFinished && result == null;
    final isWaiting = run != null && run.isFinished && result == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              screenPadding,
              12,
              screenPadding,
              16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                _heading(context, isShort: isRunning),
                if (isRunning)
                  ProtocolPlayer(controller: _controller!, targets: _targets)
                else if (isWaiting)
                  ..._finished(context, run)
                else if (result != null)
                  _saved(context, result)
                else
                  ..._before(context),
                if (_exercise.notes.isNotEmpty && !isWaiting && result == null)
                  _cues(context),
                if (isRunning)
                  TextButton(
                    onPressed: _finishEarly,
                    child: Text(tr('Zakończ wcześniej', 'Finish early')),
                  ),
              ],
            ),
          ),
        ),
        if (run == null && result == null)
          _action(
            icon: Icons.play_arrow_rounded,
            label: tr('Zacznij protokół', 'Start the protocol'),
            onPressed: _start,
          )
        else if (isWaiting && run.laps.isNotEmpty)
          _action(
            icon: Icons.check_rounded,
            label: tr('Zapisz wynik', 'Save the result'),
            onPressed: () => _form.currentState?.save(),
          ),
      ],
    );
  }

  IntensityTargets get _targets =>
      SettingsScope.maybeOf(context)?.current.intensityTargets ??
      const IntensityTargets();

  Widget _action({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) => Padding(
    padding: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 0),
    child: FilledButton.icon(
      onPressed: onPressed,
      style: FilledButton.styleFrom(minimumSize: const Size(64, 58)),
      icon: Icon(icon),
      label: Text(label),
    ),
  );

  /// W trakcie odliczania liczy się tarcza, więc nagłówek jest mniejszy.
  Widget _heading(BuildContext context, {required bool isShort}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(
            _exercise.equipmentLabel,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.tertiary,
            ),
          ),
          Text(
            _exercise.name,
            style: isShort
                ? theme.textTheme.titleLarge
                : theme.textTheme.headlineMedium,
          ),
        ],
      ),
    );
  }

  List<Widget> _before(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: ProtocolOverview(_exercise.protocol),
        ),
      ),
      if (widget.previous case final previous?)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            [
              tr(
                'Poprzednio (${formatShortDate(previous.date)}): '
                    '${keepItems(previous.result.summary)}',
                'Last time (${formatShortDate(previous.date)}): '
                    '${keepItems(previous.result.summary)}',
              ),
              if (previous.exercise.goal != _exercise.goal)
                tr(
                  'Protokół: ${previous.exercise.goal}',
                  'Protocol: ${previous.exercise.goal}',
                ),
            ].join('\n'),
            style: muted,
          ),
        ),
      if (_targets.zones == null &&
          _describesWith(IntensityTargets(zones: HeartRateZones.fromMax(200))))
        _missing(
          title: tr('Podaj tętno maksymalne', 'Enter your maximum heart rate'),
          reason: tr(
            'Przy strefach zobaczysz wtedy zakres tętna.',
            'Zones will then show a heart rate range.',
          ),
          onTap: () => Navigator.of(context).push(HeartRateScreen.own(context)),
        ),
      if (_targets.thresholdPower == null &&
          _describesWith(const IntensityTargets(thresholdPower: 200)))
        _missing(
          title: tr('Podaj moc progową (FTP)', 'Enter your threshold power'),
          reason: tr(
            'Przy „% FTP” zobaczysz wtedy waty.',
            '“% FTP” will then show watts.',
          ),
          onTap: _enterPower,
        ),
    ];
  }

  /// Zachęta do wpisania wartości, bez której plan nie pokaże liczb.
  Widget _missing({
    required String title,
    required String reason,
    required VoidCallback onTap,
  }) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.only(left: 18, right: 12),
      title: Text(title),
      subtitle: TileDescription(reason),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    ),
  );

  /// Czy [sample] przeliczyłby którąś intensywność z tego protokołu.
  bool _describesWith(IntensityTargets sample) => _exercise.protocol.steps.any(
    (step) => sample.describe(step.intensity) != null,
  );

  Future<void> _enterPower() async {
    final settings = SettingsScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final entered = await showThresholdPowerDialog(context, initial: null);
    if (entered == null) return;
    try {
      await settings.change(settings.current.withThresholdPower(entered.power));
    } on AppException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Widget _cues(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Text(tr('Wskazówki', 'Cues'), style: theme.textTheme.titleMedium),
            for (final note in _exercise.notes)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 10,
                children: [
                  const Text('•'),
                  Expanded(child: Text(note)),
                ],
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _finished(BuildContext context, ProtocolRun run) {
    final theme = Theme.of(context);
    final done = run.laps.fold(Duration.zero, (sum, lap) => sum + lap.duration);
    return [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(
          run.laps.isEmpty
              ? tr(
                  'Żaden odcinek nie został zrobiony.',
                  'No interval was done.',
                )
              : tr(
                  'Zrobione: ${formatDuration(done)}. Wpisz, co było na '
                      'ekranie w odcinkach wysiłku, albo zostaw puste.',
                  'Done: ${formatDuration(done)}. Enter what the screen showed '
                      'during the work intervals, or leave it empty.',
                ),
          style: theme.textTheme.bodyLarge,
        ),
      ),
      if (run.laps.isNotEmpty)
        EnduranceResultForm(
          key: _form,
          exercise: _exercise,
          run: run,
          initial: _undone,
          previous: widget.previous?.result,
          machine: SettingsScope.maybeOf(context)?.current.stairMachine,
          onSave: _save,
        ),
      TextButton(
        onPressed: _restart,
        child: Text(tr('Zacznij protokół od nowa', 'Start the protocol again')),
      ),
    ];
  }

  Widget _saved(BuildContext context, EnduranceResult result) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        minTileHeight: 64,
        leading: Icon(Icons.check_circle_rounded, color: colors.secondary),
        title: Text(keepItems(result.summary)),
        subtitle: TileDescription(_exercise.goal),
        trailing: IconButton(
          onPressed: _undo,
          tooltip: tr('Popraw wynik', 'Correct the result'),
          icon: const Icon(Icons.undo_rounded),
        ),
      ),
    );
  }
}
