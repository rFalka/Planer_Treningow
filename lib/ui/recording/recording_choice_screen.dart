import 'package:material_ui/material_ui.dart';

import '../../domain/formatting.dart' show formatDistance;
import '../../domain/language.dart';
import '../../domain/recording/activity.dart';
import '../../domain/recording/recording.dart';
import '../formatting.dart';
import '../theme.dart';
import '../widgets/large_title_bar.dart';

/// Lista treningów z wybranych plików: jeden do otwarcia albo kilka do
/// porównania.
class RecordingChoiceScreen extends StatefulWidget {
  const RecordingChoiceScreen({super.key, required this.recordings, this.like});

  static Route<List<Recording>> route(
    List<Recording> recordings, {
    Recording? like,
  }) => MaterialPageRoute(
    builder: (_) => RecordingChoiceScreen(recordings: recordings, like: like),
  );

  final List<Recording> recordings;

  /// Trening, do którego dobiera się resztę; podobne są od razu zaznaczone.
  final Recording? like;

  @override
  State<RecordingChoiceScreen> createState() => _RecordingChoiceScreenState();
}

class _RecordingChoiceScreenState extends State<RecordingChoiceScreen> {
  /// Od najnowszego, a bez daty na końcu.
  late final List<Recording> _all = [...widget.recordings]
    ..sort((a, b) => b.start.compareTo(a.start));

  late final Set<Recording> _chosen = {
    if (widget.like case final like?)
      for (final recording in _all)
        if (_isLike(recording, like)) recording,
  };

  /// Pokazywana dyscyplina; `null` oznacza wszystkie.
  Activity? _activity;

  List<Recording> get _shown => [
    for (final recording in _all)
      if (_activity == null || recording.activity == _activity) recording,
  ];

  /// Ta sama dyscyplina i długość z dokładnością do 5%.
  static bool _isLike(Recording recording, Recording like) =>
      recording.activity == like.activity &&
      (recording.seconds - like.seconds).abs() <= like.seconds * 0.05;

  void _toggle(Recording recording) => setState(
    () => _chosen.contains(recording)
        ? _chosen.remove(recording)
        : _chosen.add(recording),
  );

  void _toggleShown() => setState(() {
    final shown = _shown;
    shown.every(_chosen.contains)
        ? _chosen.removeAll(shown)
        : _chosen.addAll(shown);
  });

  String get _action => switch (_chosen.length) {
    _ when widget.like != null => tr(
      'Porównaj (${_chosen.length})',
      'Compare (${_chosen.length})',
    ),
    0 || 1 => tr('Otwórz', 'Open'),
    final count => tr('Porównaj ($count)', 'Compare ($count)'),
  };

  @override
  Widget build(BuildContext context) {
    final counts = <Activity, int>{};
    for (final recording in _all) {
      counts.update(
        recording.activity,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    final shown = _shown;
    return Scaffold(
      appBar: LargeTitleBar(
        title: tr('Wybierz treningi', 'Choose workouts'),
        bottom: TitleCaption(
          countOf(
            _all.length,
            tr('trening', 'workout'),
            tr('treningi', 'workouts'),
            tr('treningów', 'workouts'),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 24),
        children: [
          if (counts.length > 1) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: Text(tr('Wszystkie', 'All')),
                  selected: _activity == null,
                  onSelected: (_) => setState(() => _activity = null),
                ),
                for (final MapEntry(key: activity, value: count)
                    in counts.entries)
                  ChoiceChip(
                    label: Text('${activity.label} ($count)'),
                    selected: _activity == activity,
                    onSelected: (_) => setState(() => _activity = activity),
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                CheckboxListTile(
                  title: Text(
                    tr('Zaznacz wszystkie', 'Select all'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  value: shown.every(_chosen.contains),
                  onChanged: (_) => _toggleShown(),
                ),
                for (final recording in shown) ...[
                  const Divider(),
                  CheckboxListTile(
                    title: Text(
                      [
                        recording.activity.label,
                        formatClock(recording.length),
                      ].join(' · '),
                    ),
                    subtitle: Text(
                      [
                        recording.hasDate
                            ? formatDateTime(recording.start.toLocal())
                            : tr('bez daty', 'no date'),
                        if (recording.metersIn() case final meters?
                            when meters > 0)
                          formatDistance(meters),
                      ].join(' · '),
                    ),
                    value: _chosen.contains(recording),
                    onChanged: (_) => _toggle(recording),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(screenPadding),
        child: FilledButton(
          onPressed: _chosen.isEmpty
              ? null
              : () => Navigator.of(context).pop([
                  for (final recording in _all)
                    if (_chosen.contains(recording)) recording,
                ]),
          style: FilledButton.styleFrom(minimumSize: const Size(64, 56)),
          child: Text(_action),
        ),
      ),
    );
  }
}
