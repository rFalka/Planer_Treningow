import 'package:material_ui/material_ui.dart';

import '../../data/client_repository.dart';
import '../../data/plan_repository.dart';
import '../../domain/errors.dart';
import '../../domain/heart_rate_analysis.dart';
import '../../domain/language.dart';
import '../../domain/recording/activity.dart';
import '../../domain/recording/recording.dart';
import '../../domain/recording/recording_analysis.dart';
import '../../domain/recording/recording_comparison.dart';
import '../../domain/recording/recording_setup.dart';
import '../../domain/recording/workout_series.dart';
import '../../domain/time_range.dart';
import '../formatting.dart';
import '../heart_rate_screen.dart';
import '../settings_controller.dart';
import '../text_sharing.dart';
import '../theme.dart';
import '../widgets/circle_button.dart';
import '../widgets/explanations_card.dart';
import '../widgets/heart_rate_metrics.dart';
import '../widgets/heart_rate_range_stats.dart';
import '../widgets/heart_rate_zones_card.dart';
import '../widgets/interval_heart_rate_cards.dart';
import '../widgets/interval_response_card.dart';
import '../widgets/large_title_bar.dart';
import '../widgets/lighter_week_note.dart';
import '../widgets/segmented_pills.dart';
import 'best_efforts_card.dart';
import 'capacity_card.dart';
import 'channel_charts_card.dart';
import 'climbs_card.dart';
import 'comparison_screen.dart';
import 'correction_notes.dart';
import 'efficiency_card.dart';
import 'heart_cost_card.dart';
import 'interval_numbers_card.dart';
import 'parts_card.dart';
import 'recording_explanations.dart';
import 'recording_picker.dart';
import 'recording_report.dart';
import 'recording_start_view.dart';
import 'recording_summary_card.dart';
import 'report_screen.dart';
import 'series_screen.dart';
import 'split_card.dart';
import 'terrain_cards.dart';
import 'work_metrics.dart';
import 'zone_choice.dart';

/// Analiza dowolnego pliku .fit, bez planu i bez zapisywania czegokolwiek:
/// po wyjściu z ekranu wszystko znika.
class RecordingScreen extends StatefulWidget {
  const RecordingScreen({
    super.key,
    required this.clients,
    required this.plans,
    required this.sharing,
  });

  /// Podopieczni, których strefy można wybrać.
  final ClientRepository clients;

  /// Plany, z których można wziąć schemat treningu.
  final PlanRepository plans;

  /// Do wysyłania raportu.
  final TextSharing sharing;

  @override
  State<RecordingScreen> createState() => _RecordingScreenState();
}

class _RecordingScreenState extends State<RecordingScreen> {
  RecordingSetup? _setup;
  RecordingAnalysis? _analysis;
  ZoneChoice _zones = (source: '', zones: null);

  /// Treningi ostatnio wybrane do serii z otwartym.
  List<Recording> _others = const [];

  final _scroll = ScrollController();
  bool _isReading = false;
  String? _error;

  /// Zaznaczony fragment i numer interwału, jeśli to on jest zaznaczony.
  TimeRange? _selection;
  int? _interval;

  /// Powiększony fragment; `null` pokazuje całość.
  TimeRange? _window;
  int _tab = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Z kilku wybranych treningów otwiera najnowszy i zestawia z nim resztę.
  Future<void> _open() async {
    final chosen = await _pick();
    if (chosen.isEmpty || !mounted) return;
    _show(chosen.first);
    if (chosen.length > 1) await _compareWith(chosen.sublist(1));
  }

  Future<List<Recording>> _pick({Recording? like}) async {
    setState(() => _error = null);
    try {
      return await pickRecordings(
        context,
        like: like,
        onReading: (isReading) {
          if (mounted) setState(() => _isReading = isReading);
        },
      );
    } on AppException catch (error) {
      if (mounted) setState(() => _error = error.message);
      return const [];
    }
  }

  Future<void> _compare() async {
    final others = await _pick(like: _analysis!.recording);
    if (others.isNotEmpty && mounted) await _compareWith(others);
  }

  /// Zestawia otwarty trening z [others], z tymi samymi strefami i podziałem:
  /// jeden obok niego, a kilka jako serię.
  Future<void> _compareWith(List<Recording> others) async {
    if (others.length > 1) return _showSeries(others);
    await Navigator.of(context).push(
      ComparisonScreen.route(
        RecordingComparison(
          _analysis!,
          _analysisOf(_setup!.appliedTo(others.single)),
        ),
      ),
    );
  }

  Future<void> _showSeries(List<Recording> others) async {
    final (setup, analysis) = (_setup!, _analysis!);
    setState(() {
      _others = others;
      _isReading = true;
    });
    final series = await WorkoutSeries.like(
      setup,
      others,
      analyze: (other) => other == setup ? analysis : _analysisOf(other),
      pause: () => WidgetsBinding.instance.endOfFrame,
    );
    if (!mounted) return;
    setState(() => _isReading = false);
    await Navigator.of(context).push(
      SeriesScreen.route(
        series: series,
        opened: analysis,
        sharing: widget.sharing,
      ),
    );
  }

  void _report(RecordingAnalysis analysis) => Navigator.of(context).push(
    ReportScreen.route(
      sections: RecordingReport.sectionsOf(analysis),
      write: ({required sections, required comment, required author}) =>
          RecordingReport(
            analysis,
            sections: sections,
            comment: comment,
            author: author,
          ),
      sharing: widget.sharing,
    ),
  );

  void _show(Recording recording) {
    _others = const [];
    _zones = firstZones(
      fromFile: recording.zones,
      own: SettingsScope.of(context).current.heartRateZones,
    );
    _tab = 0;
    _apply(RecordingSetup(recording));
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  /// Liczy wszystko od nowa po zmianie zapisu albo podziału.
  void _apply(RecordingSetup setup) {
    final isSame = _setup?.recording == setup.recording;
    setState(() {
      _setup = setup;
      _analysis = _analysisOf(setup);
      _interval = null;
      if (!isSame) {
        _selection = null;
        _window = null;
      }
    });
  }

  RecordingAnalysis _analysisOf(RecordingSetup setup) => RecordingAnalysis(
    recording: setup.recording,
    split: setup.split,
    zones: _zones.zones,
    machine: SettingsScope.of(context).current.stairMachine,
  );

  Future<void> _changeZones() async {
    final settings = SettingsScope.of(context).current;
    final fromFile = _setup!.recording.zones;
    final clients = settings.showsClients
        ? await widget.clients.loadAll()
        : const <Never>[];
    if (!mounted) return;
    final choice = await chooseZones(
      context,
      current: _zones,
      choices: [
        if (fromFile != null) (source: zonesFromFile, zones: fromFile),
        if (settings.heartRateZones case final own?)
          (source: ownZones, zones: own),
        for (final client in clients)
          if (client.heartRateZones case final zones?)
            (source: client.name, zones: zones),
      ],
    );
    if (choice == null || !mounted) return;
    if (choice.zones != null) return _useZones(choice);
    await Navigator.of(context).push(
      HeartRateScreen.route(
        zones: _zones.zones,
        owner: tr('Tylko do tego pliku', 'For this file only'),
        onSave: (zones) async =>
            _useZones((source: choice.source, zones: zones)),
      ),
    );
  }

  void _useZones(ZoneChoice choice) => setState(() {
    _zones = choice;
    _analysis = _analysis!.withZones(choice.zones);
  });

  void _select(TimeRange? range, {int? interval}) => setState(() {
    _selection = range;
    _interval = interval;
  });

  /// Zaznacza interwał razem z przerwą po nim.
  void _selectInterval(int index) {
    final split = _analysis!.split;
    final range = split.work[index];
    _reveal((
      from: range.from,
      to: split.restAfter(index)?.to ?? range.to,
    ), interval: index);
  }

  /// Zaznacza fragment na całym wykresie i wraca do niego, na górę.
  void _reveal(TimeRange range, {int? interval}) {
    _window = null;
    _select(range, interval: interval);
    _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final analysis = _analysis;
    final recording = analysis?.recording;
    return Scaffold(
      appBar: LargeTitleBar(
        title:
            recording?.activity.label ??
            tr('Analiza pliku .fit', '.fit file analysis'),
        actions: [
          if (recording != null)
            CircleButton(
              icon: Icons.folder_open_rounded,
              tooltip: tr('Wybierz inny plik', 'Choose another file'),
              onPressed: _isReading ? null : _open,
            ),
        ],
        bottom: recording == null
            ? null
            : TitleCaption(
                [
                  if (recording.hasDate)
                    formatDateTime(recording.start.toLocal()),
                  formatClock(recording.length),
                ].join(' · '),
              ),
      ),
      body: analysis == null
          ? RecordingStartView(
              isReading: _isReading,
              error: _error,
              onOpen: _open,
            )
          : ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(
                screenPadding,
                8,
                screenPadding,
                24,
              ),
              children: _content(context, analysis),
            ),
    );
  }

  List<Widget> _content(BuildContext context, RecordingAnalysis analysis) {
    const gap = SizedBox(height: 12);
    final heart = analysis.heartRate;
    return [
      if (_error case final error?)
        InfoNote(
          icon: Icons.error_outline_rounded,
          title: tr('Nie udało się otworzyć pliku', 'Could not open the file'),
          text: error,
        ),
      RecordingSummaryCard(analysis.recording),
      gap,
      _FileActions(
        isReading: _isReading,
        hasSeries: _others.isNotEmpty,
        onCompare: _compare,
        onSeries: () => _showSeries(_others),
        onReport: () => _report(analysis),
      ),
      gap,
      ChannelChartsCard(
        recording: analysis.recording,
        split: analysis.split,
        zones: analysis.zones,
        window: _window ?? analysis.recording.whole,
        selection: _selection,
        onSelected: _select,
        children: [
          if (heart != null)
            HeartRateRangeStats(
              analysis: heart,
              range: _selection ?? _window,
              interval: switch (_interval) {
                final index? => heart.intervals.elementAtOrNull(index),
                null => null,
              },
              whole: tr('Cały zapis', 'Whole recording'),
            ),
          _chartActions(analysis),
        ],
      ),
      gap,
      ...correctionNotes(
        _setup!,
        doubts: analysis.doubts,
        onChanged: _apply,
        onZones: _changeZones,
      ),
      SplitCard(setup: _setup!, plans: widget.plans, onChanged: _apply),
      gap,
      ..._tabs(analysis, heart, gap),
    ];
  }

  void _trim(TimeRange range) {
    try {
      _apply(_setup!.trimmedTo(range));
    } on AppException catch (error) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Widget _chartActions(RecordingAnalysis analysis) {
    final selection = _selection;
    final interval = _interval;
    return Wrap(
      spacing: 8,
      children: [
        TextButton.icon(
          onPressed: selection == null
              ? null
              : () => setState(() {
                  _window = selection;
                  _selection = null;
                  _interval = null;
                }),
          icon: const Icon(Icons.zoom_in_rounded),
          label: Text(tr('Przybliż', 'Zoom in')),
        ),
        if (selection != null || _window != null)
          TextButton.icon(
            onPressed: () {
              _window = null;
              _select(null);
            },
            icon: const Icon(Icons.fit_screen_rounded),
            label: Text(tr('Cały wykres', 'Whole chart')),
          ),
        if (selection != null && interval == null)
          TextButton.icon(
            onPressed: () {
              _apply(_setup!.withInterval(selection));
              _select(null);
            },
            icon: const Icon(Icons.add_rounded),
            label: Text(tr('Dodaj interwał', 'Add interval')),
          ),
        if (interval != null)
          TextButton.icon(
            onPressed: () {
              _apply(_setup!.withoutInterval(interval));
              _select(null);
            },
            icon: const Icon(Icons.delete_outline_rounded),
            label: Text(tr('Usuń interwał', 'Remove interval')),
          ),
        if (selection != null)
          TextButton.icon(
            onPressed: () => _trim(selection),
            icon: const Icon(Icons.content_cut_rounded),
            label: Text(tr('Przytnij do zaznaczenia', 'Crop to selection')),
          ),
      ],
    );
  }

  List<Widget> _tabs(
    RecordingAnalysis analysis,
    HeartRateAnalysis? heart,
    Widget gap,
  ) {
    final activity = analysis.recording.activity;
    final terrain = analysis.terrain;
    final parts = PartsCard(analysis, onSelected: _reveal);
    final tabs = [
      if (analysis.split.hasIntervals)
        (
          name: tr('Interwały', 'Intervals'),
          cards: [
            IntervalNumbersCard(analysis, onSelected: _selectInterval),
            if (parts.isUseful) parts,
            if (heart != null && IntervalResponseCard.fits(heart))
              IntervalResponseCard(heart, others: responseNumbers(analysis)),
            if (heart != null) IntervalOverlayCard(heart),
          ],
        ),
      (
        name: tr('Wskaźniki', 'Metrics'),
        cards: [
          if (heart != null) MetricsCard(heartRateMetrics(heart)),
          if (parts.isUseful && !analysis.split.hasIntervals) parts,
          if (heart != null)
            HeartRateZonesCard(
              heart,
              source: _zones.source,
              onEdit: _changeZones,
            ),
          if (analysis.capacity case final capacity?) CapacityCard(capacity),
          if (analysis.efficiency != null) EfficiencyCard(analysis),
          if (analysis.efficiency?.cost case final cost?)
            HeartCostCard(cost, recording: analysis.recording),
          if (powerMetrics(analysis) case final power when power.isNotEmpty)
            MetricsCard(power),
          if (techniqueMetrics(analysis) case final technique
              when technique.isNotEmpty)
            MetricsCard(technique),
          if (BestEffortsCard.fits(analysis))
            BestEffortsCard(analysis, onSelected: _reveal),
          ExplanationsCard([
            if (heart != null) ...heartRateExplanations,
            ...recordingExplanations(analysis),
          ]),
        ],
      ),
      if (analysis.elevation != null || analysis.recording.hasRoute)
        (
          name: tr('Trasa', 'Route'),
          cards: [
            if (terrain != null) TerrainCard(terrain, activity: activity),
            if (terrain != null &&
                activity != Activity.skiing &&
                terrain.climbs.isNotEmpty)
              ClimbsCard(terrain, onSelected: _reveal),
            if (analysis.recording.hasRoute)
              RouteCard(analysis, selection: _selection),
            if (analysis.elevation != null) ElevationCard(analysis),
          ],
        ),
    ];
    // W górach najwięcej mówi teren.
    if (activity.isLedByTerrain && terrain != null) {
      tabs.insert(0, tabs.removeLast());
    }
    final tab = tabs[_tab < tabs.length ? _tab : 0];
    return [
      if (tabs.length > 1) ...[
        SegmentedPills(
          labels: [for (final tab in tabs) tab.name],
          selected: tabs.indexOf(tab),
          onSelected: (index) => setState(() => _tab = index),
        ),
        gap,
      ],
      for (final (index, card) in tab.cards.indexed) ...[
        if (index > 0) gap,
        card,
      ],
    ];
  }
}

/// Co jeszcze można zrobić z otwartym plikiem.
class _FileActions extends StatelessWidget {
  const _FileActions({
    required this.isReading,
    required this.hasSeries,
    required this.onCompare,
    required this.onSeries,
    required this.onReport,
  });

  /// Czy właśnie wczytują się inne pliki.
  final bool isReading;

  /// Czy są inne treningi wybrane do serii z otwartym. Ile z nich do niej
  /// pasuje, wiadomo dopiero po policzeniu.
  final bool hasSeries;
  final VoidCallback onCompare;

  /// Otwiera serię jeszcze raz, np. po zmianie schematu.
  final VoidCallback onSeries;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      Row(
        spacing: 12,
        children: [
          Expanded(
            child: _button(
              label: tr('Porównaj', 'Compare'),
              icon: isReading
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : const Icon(Icons.compare_arrows_rounded),
              onPressed: isReading ? null : onCompare,
            ),
          ),
          Expanded(
            child: _button(
              label: tr('Raport', 'Report'),
              icon: const Icon(Icons.ios_share_rounded),
              onPressed: onReport,
            ),
          ),
        ],
      ),
      if (hasSeries)
        _button(
          label: tr('Seria treningów', 'Workout series'),
          icon: const Icon(Icons.show_chart_rounded),
          onPressed: isReading ? null : onSeries,
        ),
    ],
  );

  static Widget _button({
    required String label,
    required Widget icon,
    required VoidCallback? onPressed,
  }) => FilledButton.tonalIcon(
    onPressed: onPressed,
    icon: icon,
    label: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
  );
}
