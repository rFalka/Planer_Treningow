import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../../domain/recording/activity.dart';
import '../../domain/recording/terrain.dart';
import '../../domain/time_range.dart';
import '../formatting.dart';
import '../widgets/interval_heart_rate_cards.dart';
import '../widgets/section_card.dart';

/// Podejścia, zejścia, płaskie odcinki i postoje: ile trwały i przy jakim
/// tętnie.
class TerrainCard extends StatelessWidget {
  const TerrainCard(this.terrain, {super.key, required this.activity});

  final Terrain terrain;
  final Activity activity;

  String _nameOf(TerrainKind kind) => switch ((kind, activity)) {
    (TerrainKind.climb, Activity.skiing) => tr('Wyciągi', 'Lifts'),
    (TerrainKind.climb, Activity.cycling) => tr('Podjazdy', 'Climbs'),
    (TerrainKind.climb, _) => tr('Podejścia', 'Climbs'),
    (TerrainKind.descent, Activity.skiing || Activity.cycling) => tr(
      'Zjazdy',
      'Descents',
    ),
    (TerrainKind.descent, _) => tr('Zejścia', 'Descents'),
    (TerrainKind.flat, _) => tr('Płasko', 'Flat'),
    (TerrainKind.stop, _) => tr('Postoje', 'Stops'),
  };

  List<String> _rowOf(TerrainKind kind) {
    final time = terrain.timeIn(kind);
    final beats = terrain.beatsIn(kind);
    final meters = terrain.metersIn(kind);
    final isSloping = kind == TerrainKind.climb || kind == TerrainKind.descent;
    return [
      _nameOf(kind),
      formatClock(time),
      beats == null ? '–' : '${beats.round()}',
      isSloping ? '${meters.abs().round()}' : '–',
      isSloping && time > Duration.zero
          ? '${(meters.abs() / time.inSeconds * 3600).round()}'
          : '–',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final moving = terrain.moving;
    return SectionCard(
      title: tr('Teren', 'Terrain'),
      note: tr(
        'W ruchu ${formatClock(moving)}. Podejście i zejście to nachylenie od '
            '5%, a pauza zegarka liczy się jako postój. Kolumny: czas, '
            'średnie tętno, metry w pionie i ile ich było na godzinę.',
        'Moving time ${formatClock(moving)}. A climb and a descent start at a '
            '5% gradient, and a pause of the watch counts as a stop. Columns: '
            'time, average heart rate, vertical metres and how many there '
            'were per hour.',
      ),
      children: [
        IntervalTable(
          isNumberWide: true,
          header: ['', tr('Czas', 'Time'), tr('Tętno', 'HR'), 'm', 'm/h'],
          rows: [
            for (final kind in TerrainKind.values)
              if (terrain.timeIn(kind) >= const Duration(minutes: 1))
                _rowOf(kind),
          ],
        ),
      ],
    );
  }
}

/// Dłuższe podejścia po kolei i to, czy na podobnych serce pracowało tak samo.
class ClimbsCard extends StatelessWidget {
  const ClimbsCard(this.terrain, {super.key, required this.onSelected});

  /// Z co najmniej jednym dłuższym podejściem.
  final Terrain terrain;

  /// Dostaje fragment zapisu z dotkniętym podejściem.
  final ValueChanged<TimeRange> onSelected;

  static String _percent(double share) => '${(share * 100).round()}%';

  String? get _conclusion => switch (terrain.similarClimbs) {
    (:final first, :final last, :final change) => [
      tr(
        'Podobne podejścia: od ${formatClock(first.range.from)} '
            '${first.climbPerHour.round()} m/h przy tętnie '
            '${first.beats!.round()}, a od ${formatClock(last.range.from)} '
            '${last.climbPerHour.round()} m/h przy ${last.beats!.round()}.',
        'Similar climbs: from ${formatClock(first.range.from)} '
            '${first.climbPerHour.round()} m/h at a heart rate of '
            '${first.beats!.round()}, and from ${formatClock(last.range.from)} '
            '${last.climbPerHour.round()} m/h at ${last.beats!.round()}.',
      ),
      if (change <= -0.05)
        tr(
          'Na tyle samo uderzeń przypadało o ${_percent(-change)} mniej metrów '
              'w górę.',
          'The same number of beats gave ${_percent(-change)} fewer metres '
              'up.',
        )
      else
        tr(
          'Na tyle samo uderzeń przypadało co najmniej tyle samo metrów.',
          'The same number of beats gave at least as many metres.',
        ),
    ].join(' '),
    null => null,
  };

  @override
  Widget build(BuildContext context) {
    final hasBeats = terrain.climbs.any((climb) => climb.beats != null);
    return SectionCard(
      title: tr('Podejścia po kolei', 'Climbs one by one'),
      note: [
        tr(
          'Od 40 m w górę: początek, metry, średnie nachylenie, metry na '
              'godzinę ruchu i tętno. Porównuj podejścia o podobnym '
              'nachyleniu.',
          'From 40 m up: the start, metres, average gradient, metres per hour '
              'of movement and heart rate. Compare climbs with a similar '
              'gradient.',
        ),
        tr(
          'Dotknij wiersza, żeby zaznaczyć podejście na wykresie.',
          'Tap a row to select the climb on the chart.',
        ),
      ].join(' '),
      children: [
        if (_conclusion case final conclusion?)
          Text(conclusion, style: Theme.of(context).textTheme.bodyMedium),
        IntervalTable(
          header: [
            '',
            tr('Od', 'From'),
            'm',
            '%',
            'm/h',
            if (hasBeats) tr('Tętno', 'HR'),
          ],
          rows: [
            for (final (index, climb) in terrain.climbs.indexed)
              [
                '${index + 1}',
                formatClock(climb.range.from),
                '${climb.up.round()}',
                '${(climb.grade * 100).round()}',
                '${climb.climbPerHour.round()}',
                if (hasBeats)
                  climb.beats == null ? '–' : '${climb.beats!.round()}',
              ],
          ],
          onSelected: (index) => onSelected(terrain.climbs[index].range),
        ),
      ],
    );
  }
}
