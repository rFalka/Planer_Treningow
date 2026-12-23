import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/formatting.dart';
import '../../domain/language.dart';
import '../../domain/recording/channel.dart';
import '../../domain/recording/elevation.dart';
import '../../domain/recording/recording.dart';
import '../../domain/recording/recording_analysis.dart';
import '../../domain/recording/smoothing.dart';
import '../widgets/chart_axis.dart';
import '../widgets/section_card.dart';
import '../widgets/segmented_pills.dart';
import '../widgets/stat_tile.dart';
import '../widgets/time_chart.dart';

/// Przewyższenie, nachylenie i profil trasy.
class ElevationCard extends StatefulWidget {
  const ElevationCard(this.analysis, {super.key});

  /// Z policzonym przewyższeniem.
  final RecordingAnalysis analysis;

  @override
  State<ElevationCard> createState() => _ElevationCardState();
}

class _ElevationCardState extends State<ElevationCard> {
  late List<double> _profile = _readProfile();

  Elevation get _elevation => widget.analysis.elevation!;

  /// Odstęp między punktami profilu: na krótkiej trasie 10 m, na długiej
  /// więcej, bo i tak nie byłoby tego widać.
  int get _step {
    final meters = _elevation.metersAt(widget.analysis.recording.length);
    return meters > 30000
        ? 100
        : meters > 6000
        ? 20
        : 10;
  }

  List<double> _readProfile() => _elevation.profile(step: _step);

  @override
  void didUpdateWidget(ElevationCard old) {
    super.didUpdateWidget(old);
    if (old.analysis.recording != widget.analysis.recording) {
      _profile = _readProfile();
    }
  }

  @override
  Widget build(BuildContext context) {
    final elevation = _elevation;
    final total = elevation.total;
    final whole = widget.analysis.recording.whole;
    final flat = elevation.flatSpeedIn(whole);
    final unit = widget.analysis.recording.activity.speedUnit;
    return SectionCard(
      title: tr('Wysokość', 'Elevation'),
      note: tr(
        'Podejścia liczą się od 2 m, a nachylenie na odcinkach 100 m, bo '
            'mniejsze zmiany to zwykle błąd czujnika.',
        'Climbs count from 2 m and the gradient over 100 m, because smaller '
            'changes are usually sensor errors.',
      ),
      children: [
        TimeChart(
          height: 180,
          lines: [
            (
              values: _profile,
              color: Theme.of(context).colorScheme.tertiary,
              width: 2,
            ),
          ],
          axis: const PlainAxis(least: 20),
          positions: DistanceAxis(metersPerStep: _step),
          window: (
            from: Duration.zero,
            to: Duration(seconds: math.max(1, _profile.length - 1)),
          ),
          describe: (position) => [
            formatDistance(position.inSeconds * _step),
            if (_profile.elementAtOrNull(position.inSeconds) case final meters?)
              tr('${meters.round()} m n.p.m.', '${meters.round()} m a.s.l.'),
          ].join(' · '),
          semanticsLabel: tr('Profil trasy', 'Route profile'),
        ),
        Wrap(
          spacing: 26,
          runSpacing: 12,
          children: [
            StatTile(label: tr('W górę', 'Up'), value: '${total.up.round()} m'),
            StatTile(
              label: tr('W dół', 'Down'),
              value: '${total.down.round()} m',
            ),
            StatTile(
              label: tr('Najbardziej stromo', 'Steepest'),
              value:
                  '${_percent(elevation.steepestUp)} / '
                  '${_percent(elevation.steepestDown)}',
            ),
            if (flat != null)
              StatTile(
                label: tr('Tempo po płaskim', 'Flat pace'),
                value: unit.format(flat),
              ),
          ],
        ),
      ],
    );
  }

  static String _percent(double grade) {
    final percent = (grade * 100).round();
    return percent < 0 ? '−${-percent}%' : '$percent%';
  }
}

/// Kształt trasy, bez mapy w tle, pokolorowany według tętna, tempa albo
/// wysokości.
class RouteCard extends StatefulWidget {
  const RouteCard(this.analysis, {super.key, this.selection});

  /// Z zapisaną trasą.
  final RecordingAnalysis analysis;

  /// Fragment zaznaczony na wykresach.
  final TimeRange? selection;

  @override
  State<RouteCard> createState() => _RouteCardState();
}

class _RouteCardState extends State<RouteCard> {
  int _coloring = 0;
  late List<Offset?> _points = _pointsOf(_recording);

  Recording get _recording => widget.analysis.recording;

  @override
  void didUpdateWidget(RouteCard old) {
    super.didUpdateWidget(old);
    if (old.analysis.recording != _recording) _points = _pointsOf(_recording);
  }

  List<Channel> get _channels => [
    for (final channel in const [
      Channel.speed,
      Channel.heartRate,
      Channel.power,
      Channel.altitude,
    ])
      if (_recording.has(channel)) channel,
  ].take(3).toList();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final channels = _channels;
    final channel = channels.elementAtOrNull(
      math.min(_coloring, channels.length - 1),
    );
    final activity = _recording.activity;
    final values = channel == null
        ? const <double>[]
        : _recording.smoothedOf(channel, 15);
    final known = [
      for (final value in values)
        if (!value.isNaN) value,
    ];
    final limits = known.isEmpty
        ? const <double>[]
        : [
            for (var step = 1; step < _shades; step++)
              percentile(known, step / _shades),
          ];
    Color shade(int index) => Color.alphaBlend(
      colors.tertiary.withValues(alpha: 0.25 + 0.75 * index / (_shades - 1)),
      colors.surfaceContainer,
    );
    return SectionCard(
      title: tr('Trasa', 'Route'),
      note: tr(
        'Pełna kropka to początek, pusta to koniec.',
        'The full dot is the start, the empty one is the end.',
      ),
      children: [
        if (channels.length > 1)
          SegmentedPills(
            labels: [for (final channel in channels) channel.labelIn(activity)],
            selected: math.min(_coloring, channels.length - 1),
            onSelected: (index) => setState(() => _coloring = index),
          ),
        Semantics(
          label: tr('Kształt trasy', 'The shape of the route'),
          child: SizedBox(
            height: 280,
            child: CustomPaint(
              painter: _RoutePainter(
                points: _points,
                shades: [
                  for (final value in values)
                    value.isNaN
                        ? null
                        : limits.where((limit) => value >= limit).length,
                ],
                colors: [
                  for (var index = 0; index < _shades; index++) shade(index),
                ],
                selection: widget.selection,
                selected: colors.secondary,
                marker: colors.onSurface,
                background: colors.surfaceContainer,
                scaleStyle: theme.textTheme.bodySmall!.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
        if (channel != null && known.isNotEmpty)
          Row(
            spacing: 8,
            children: [
              Text(
                channel.format(percentile(known, 0.05), activity),
                style: theme.textTheme.bodySmall,
              ),
              for (var index = 0; index < _shades; index++)
                Expanded(
                  child: Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: shade(index),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              Text(
                channel.format(percentile(known, 0.95), activity),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
      ],
    );
  }

  /// Tyle odcieni wystarcza, żeby odróżnić wolne miejsca od szybkich.
  static const _shades = 5;

  /// Punkty w metrach od środka trasy; `null` w sekundach bez pozycji.
  static List<Offset?> _pointsOf(Recording recording) {
    final latitudes = recording.valuesOf(Channel.latitude);
    final longitudes = recording.valuesOf(Channel.longitude);
    final middle = latitudes.firstWhere((value) => !value.isNaN);
    // Na tak małym obszarze Ziemia jest płaska, tylko południki się
    // zbliżają, im dalej od równika.
    const metersPerDegree = 111320.0;
    final scale = math.cos(middle * math.pi / 180);
    return [
      for (final (second, latitude) in latitudes.indexed)
        latitude.isNaN || longitudes[second].isNaN
            ? null
            : Offset(
                longitudes[second] * metersPerDegree * scale,
                -latitude * metersPerDegree,
              ),
    ];
  }
}

class _RoutePainter extends CustomPainter {
  _RoutePainter({
    required this.points,
    required this.shades,
    required this.colors,
    required this.selection,
    required this.selected,
    required this.marker,
    required this.background,
    required this.scaleStyle,
  });

  final List<Offset?> points;

  /// Odcień w każdej sekundzie; `null` bez pomiaru.
  final List<int?> shades;
  final List<Color> colors;
  final TimeRange? selection;
  final Color selected;
  final Color marker;
  final Color background;
  final TextStyle scaleStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final known = points.nonNulls.toList();
    if (known.isEmpty) return;
    var bounds = Rect.fromPoints(known.first, known.first);
    for (final point in known) {
      bounds = bounds.expandToInclude(Rect.fromPoints(point, point));
    }
    const margin = 12.0;
    // Miejsce na podziałkę pod trasą.
    final area = Rect.fromLTRB(
      margin,
      margin,
      size.width - margin,
      size.height - margin - 24,
    );
    final scale = math.min(
      area.width / math.max(bounds.width, 1),
      area.height / math.max(bounds.height, 1),
    );
    Offset place(Offset point) => area.center + (point - bounds.center) * scale;

    if (selection case final selection?) {
      _paintPart(
        canvas,
        place,
        selection.from.inSeconds,
        selection.to.inSeconds,
        selected.withValues(alpha: 0.45),
        11,
      );
    }
    // Każdy odcień jest jedną ścieżką, bo osobne kreski byłyby za wolne.
    final paths = [for (final _ in colors) Path()];
    final plain = Path();
    Offset? last;
    for (final (second, point) in points.indexed) {
      if (point == null) {
        last = null;
        continue;
      }
      final next = place(point);
      if (last case final from?) {
        final shade = shades.elementAtOrNull(second);
        (shade == null ? plain : paths[shade])
          ..moveTo(from.dx, from.dy)
          ..lineTo(next.dx, next.dy);
      }
      last = next;
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(plain, paint..color = colors.first);
    for (final (index, path) in paths.indexed) {
      canvas.drawPath(path, paint..color = colors[index]);
    }
    _paintEnd(canvas, place(known.last), isFilled: false);
    _paintEnd(canvas, place(known.first), isFilled: true);
    _paintScale(canvas, size, scale);
  }

  void _paintPart(
    Canvas canvas,
    Offset Function(Offset point) place,
    int from,
    int to,
    Color color,
    double width,
  ) {
    final path = Path();
    var isDrawing = false;
    for (var second = from; second < to && second < points.length; second++) {
      final point = points[second];
      if (point == null) {
        isDrawing = false;
        continue;
      }
      final position = place(point);
      isDrawing
          ? path.lineTo(position.dx, position.dy)
          : path.moveTo(position.dx, position.dy);
      isDrawing = true;
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  void _paintEnd(Canvas canvas, Offset position, {required bool isFilled}) {
    canvas
      ..drawCircle(position, 7.5, Paint()..color = background)
      ..drawCircle(position, 6, Paint()..color = marker);
    if (!isFilled) {
      canvas.drawCircle(position, 3.5, Paint()..color = background);
    }
  }

  /// Kreska o okrągłej długości, np. 500 m, żeby było widać wielkość trasy.
  void _paintScale(Canvas canvas, Size size, double scale) {
    final longest = size.width / 3 / scale;
    final meters = const [
      50000,
      20000,
      10000,
      5000,
      2000,
      1000,
      500,
      200,
      100,
      50,
      20,
    ].firstWhere((meters) => meters <= longest, orElse: () => 10);
    final label = TextPainter(
      text: TextSpan(text: formatDistance(meters), style: scaleStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    final y = size.height - 8;
    final line = Paint()
      ..color = scaleStyle.color!
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(2, y), Offset(2 + meters * scale, y), line);
    label.paint(canvas, Offset(2 + meters * scale + 8, y - label.height / 2));
  }

  @override
  bool shouldRepaint(_RoutePainter old) =>
      old.points != points ||
      old.shades != shades ||
      old.selection != selection ||
      old.marker != marker;
}
