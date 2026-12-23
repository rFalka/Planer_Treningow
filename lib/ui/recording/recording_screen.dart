import 'package:material_ui/material_ui.dart';

import '../../data/client_repository.dart';
import '../../data/fit_reader.dart';
import '../../domain/errors.dart';
import '../../domain/formatting.dart';
import '../../domain/heart_rate_analysis.dart';
import '../../domain/language.dart';
import '../../domain/recording/channel.dart';
import '../../domain/recording/recording.dart';
import '../../domain/recording/recording_analysis.dart';
import '../../domain/recording/recording_setup.dart';
import '../../domain/time_range.dart';
import '../file_exchange.dart';
import '../formatting.dart';
import '../heart_rate_screen.dart';
import '../settings_controller.dart';
import '../theme.dart';
import '../widgets/circle_button.dart';
import '../widgets/explanations_card.dart';
import '../widgets/heart_rate_metrics.dart';
import '../widgets/heart_rate_range_stats.dart';
import '../widgets/heart_rate_zones_card.dart';
import '../widgets/interval_heart_rate_cards.dart';
import '../widgets/large_title_bar.dart';
import '../widgets/lighter_week_note.dart';
import '../widgets/segmented_pills.dart';
import '../widgets/stat_tile.dart';
import 'channel_charts_card.dart';
import 'interval_numbers_card.dart';
import 'split_card.dart';
import 'zone_choice.dart';

/// Analiza dowolnego pliku .fit, bez planu i bez zapisywania czegokolwiek:
/// po wyjściu z ekranu wszystko znika.
class RecordingScreen extends StatefulWidget {
  const RecordingScreen({super.key, required this.clients});

  /// Podopieczni, których strefy można wybrać.
  final ClientRepository clients;

  @override
  State<RecordingScreen> createState() => _RecordingScreenState();
}

class _RecordingScreenState extends State<RecordingScreen> {
  RecordingSetup? _setup;
  RecordingAnalysis? _analysis;
  ZoneChoice _zones = (source: '', zones: null);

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

  Future<void> _open() async {
    final files = FilesScope.of(context);
    setState(() => _error = null);
    try {
      final bytes = await files.open(
        title: tr('Wybierz plik .fit', 'Choose a .fit file'),
      );
      if (bytes == null || !mounted) return;
      // Najpierw kółko, a dopiero potem liczenie, które zajmuje całą klatkę.
      setState(() => _isReading = true);
      await WidgetsBinding.instance.endOfFrame;
      final recordings = readRecordings(bytes);
      if (!mounted) return;
      setState(() => _isReading = false);
      final recording = recordings.length == 1
          ? recordings.single
          : await _chooseRecording(recordings);
      if (recording != null && mounted) _show(recording);
    } on AppException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _isReading = false);
    }
  }

  /// Plik z kilkoma dyscyplinami, np. z triathlonu.
  Future<Recording?> _chooseRecording(List<Recording> recordings) =>
      showDialog<Recording>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(
            tr(
              'W pliku jest kilka treningów',
              'There are several workouts in the file',
            ),
          ),
          children: [
            for (final recording in recordings)
              SimpleDialogOption(
                onPressed: () => Navigator.of(context).pop(recording),
                child: Text(
                  '${recording.activity.label} · '
                  '${formatClock(recording.length)}',
                ),
              ),
          ],
        ),
      );

  void _show(Recording recording) {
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
      _analysis = RecordingAnalysis(
        recording: setup.recording,
        split: setup.split,
        zones: _zones.zones,
        machine: SettingsScope.of(context).current.stairMachine,
      );
      _interval = null;
      if (!isSame) {
        _selection = null;
        _window = null;
      }
    });
  }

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

  /// Zaznacza interwał razem z przerwą po nim i wraca na górę, do wykresów.
  void _selectInterval(int index) {
    final split = _analysis!.split;
    final range = split.work[index];
    _window = null;
    _select((
      from: range.from,
      to: split.restAfter(index)?.to ?? range.to,
    ), interval: index);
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
          ? _StartView(isReading: _isReading, error: _error, onOpen: _open)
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
      _Summary(analysis),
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
      SplitCard(setup: _setup!, onChanged: _apply),
      gap,
      ..._tabs(analysis, heart, gap),
    ];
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
      ],
    );
  }

  List<Widget> _tabs(
    RecordingAnalysis analysis,
    HeartRateAnalysis? heart,
    Widget gap,
  ) {
    final tabs = [
      if (analysis.split.hasIntervals)
        (
          name: tr('Interwały', 'Intervals'),
          cards: [
            IntervalNumbersCard(analysis, onSelected: _selectInterval),
            if (heart != null) IntervalOverlayCard(heart),
          ],
        ),
      (
        name: tr('Wskaźniki', 'Metrics'),
        cards: [
          if (heart != null) ...[
            MetricsCard(heartRateMetrics(heart)),
            HeartRateZonesCard(
              heart,
              source: _zones.source,
              onEdit: _changeZones,
            ),
            ExplanationsCard(heartRateExplanations),
          ],
        ],
      ),
    ];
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

/// Zanim ktoś wybierze plik: co to jest i co się z plikiem stanie.
class _StartView extends StatelessWidget {
  const _StartView({
    required this.isReading,
    required this.error,
    required this.onOpen,
  });

  final bool isReading;
  final String? error;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: [
                Text(
                  tr(
                    'Wybierz plik z zegarka, a zobaczysz tętno, tempo, moc '
                        'i kadencję na wspólnym wykresie oraz interwały '
                        'policzone jeden po drugim.',
                    'Choose a file from a watch to see the heart rate, pace, '
                        'power and cadence on one time axis, and the intervals '
                        'worked out one by one.',
                  ),
                  style: theme.textTheme.bodyLarge,
                ),
                Text(
                  tr(
                    'Plik zostaje na tym urządzeniu i nigdzie się nie zapisuje. '
                        'Po zamknięciu narzędzia analiza znika.\n\n'
                        'Z Garmin Connect na komputerze: otwórz trening, '
                        'a potem „Eksportuj oryginał”. Może zostać w archiwum '
                        'ZIP.',
                    'The file stays on this device and is not saved anywhere. '
                        'The analysis disappears when you close the tool.\n\n'
                        'From Garmin Connect on a computer: open the workout, '
                        'then “Export Original”. It can stay in the ZIP '
                        'archive.',
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (error case final error?)
                  Text(
                    error,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                if (isReading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(8),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else
                  FilledButton.icon(
                    onPressed: onOpen,
                    icon: const Icon(Icons.folder_open_rounded),
                    label: Text(tr('Wybierz plik .fit', 'Choose a .fit file')),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Najważniejsze liczby z całego zapisu.
class _Summary extends StatelessWidget {
  const _Summary(this.analysis);

  final RecordingAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final recording = analysis.recording;
    final activity = recording.activity;
    final pauses = recording.pausesIn();
    final meters = recording.metersIn();
    String? average(Channel channel) => switch (recording.average(channel)) {
      final value? => channel.format(value, activity),
      null => null,
    };
    final tiles = [
      (tr('Czas', 'Time'), formatClock(recording.length)),
      if (pauses >= const Duration(seconds: 30))
        (tr('W tym pauzy', 'Of which paused'), formatClock(pauses)),
      if (meters != null && meters > 0)
        (tr('Dystans', 'Distance'), formatDistance(meters)),
      for (final channel in const [
        Channel.speed,
        Channel.power,
        Channel.heartRate,
        Channel.cadence,
      ])
        if (average(channel) case final value?)
          (channel.labelIn(activity), value),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Wrap(
          spacing: 26,
          runSpacing: 12,
          children: [
            for (final (label, value) in tiles)
              StatTile(label: label, value: value),
          ],
        ),
      ),
    );
  }
}
