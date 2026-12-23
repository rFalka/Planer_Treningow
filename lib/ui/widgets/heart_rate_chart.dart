import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:material_ui/material_ui.dart';

import '../../domain/heart_rate_track.dart';
import '../../domain/heart_rate_zones.dart';
import '../formatting.dart';

/// Jedna linia: tętno w kolejnych sekundach od zera na osi, z
/// [HeartRateTrack.missing] tam, gdzie zegarek nic nie zmierzył.
typedef HeartRateLine = ({List<int> beats, Color color, double width});

/// Tło fragmentu, np. interwału; [label] stoi nad nim, jeśli się mieści.
typedef ChartBand = ({Duration from, Duration to, String label});

/// Fragment osi czasu.
typedef TimeRange = ({Duration from, Duration to});

/// Wykres tętna w czasie.
///
/// Najechanie kursorem albo dotknięcie pokazuje wartość w tej sekundzie.
/// Z [onSelected] przeciągnięcie w bok zaznacza fragment, a bez niego
/// przesuwa podpowiedź.
class HeartRateChart extends StatefulWidget {
  const HeartRateChart({
    super.key,
    required this.lines,
    required this.window,
    required this.describe,
    required this.semanticsLabel,
    this.bands = const [],
    this.zones,
    this.height = 170,
    this.selection,
    this.onSelected,
  });

  /// Linie od spodu; ostatnia jest na wierzchu.
  final List<HeartRateLine> lines;

  /// Widoczna część osi czasu.
  final TimeRange window;

  /// Tekst podpowiedzi dla chwili na osi.
  final String Function(Duration moment) describe;
  final String semanticsLabel;
  final List<ChartBand> bands;

  /// Strefy, których granice są liniami siatki. Bez nich i na mocno
  /// przybliżonym wykresie siatka ma okrągłe liczby.
  final HeartRateZones? zones;
  final double height;
  final TimeRange? selection;

  /// Wywoływane w trakcie zaznaczania; `null` znosi zaznaczenie.
  final ValueChanged<TimeRange?>? onSelected;

  @override
  State<HeartRateChart> createState() => _HeartRateChartState();
}

class _HeartRateChartState extends State<HeartRateChart> {
  /// Chwila z podpowiedzią; `null`, gdy żadnej nie wskazano.
  Duration? _cursor;

  /// Początek zaznaczania i to, co do tej pory zaznaczono. [HeartRateChart]
  /// dostaje zaznaczenie dopiero w następnej klatce.
  Duration? _dragFrom;
  TimeRange? _dragged;

  /// Krótsze zaznaczenie to przypadkowe drgnięcie palca.
  static const _shortest = Duration(seconds: 5);

  @override
  void didUpdateWidget(HeartRateChart old) {
    super.didUpdateWidget(old);
    if (old.window != widget.window) _cursor = null;
  }

  void _point(Duration? moment) {
    if (moment != _cursor) setState(() => _cursor = moment);
  }

  void _tap(Duration moment) {
    if (widget.selection != null) widget.onSelected?.call(null);
    _point(moment);
  }

  void _dragTo(Duration moment) {
    final from = _dragFrom;
    if (from == null) return _point(moment);
    final range = moment < from
        ? (from: moment, to: from)
        : (from: from, to: moment);
    _dragged = range;
    widget.onSelected!(range);
  }

  void _endDrag() {
    if (_dragged case final range? when range.to - range.from < _shortest) {
      widget.onSelected!(null);
    }
    _dragFrom = null;
    _dragged = null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final labels = theme.textTheme.bodySmall!.copyWith(
      color: colors.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Semantics(
      label: widget.semanticsLabel,
      child: ExcludeSemantics(
        child: SizedBox(
          height: widget.height,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final layout = _ChartLayout(
                lines: widget.lines,
                window: widget.window,
                zones: widget.zones,
                size: constraints.biggest,
                labels: labels,
                // Większe podpisy zabrałyby miejsce samemu wykresowi.
                scaler: MediaQuery.textScalerOf(context)
                    .clamp(maxScaleFactor: 1.3),
              );
              return MouseRegion(
                onHover: (event) =>
                    _point(layout.momentAt(event.localPosition)),
                onExit: (_) => _point(null),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  // Zaznaczenie zaczyna się tam, gdzie palec, a nie tam,
                  // gdzie gest został rozpoznany.
                  dragStartBehavior: DragStartBehavior.down,
                  onTapUp: (details) =>
                      _tap(layout.momentAt(details.localPosition)),
                  onHorizontalDragStart: (details) {
                    final moment = layout.momentAt(details.localPosition);
                    if (widget.onSelected == null) return _point(moment);
                    _dragFrom = moment;
                    _point(null);
                  },
                  onHorizontalDragUpdate: (details) =>
                      _dragTo(layout.momentAt(details.localPosition)),
                  onHorizontalDragEnd: (_) => _endDrag(),
                  onHorizontalDragCancel: _endDrag,
                  child: CustomPaint(
                    size: constraints.biggest,
                    painter: _ChartPainter(
                      layout: layout,
                      bands: widget.bands,
                      selection: widget.selection,
                      cursor: _cursor,
                      cursorLabel: switch (_cursor) {
                        final moment? => widget.describe(moment),
                        null => null,
                      },
                      colors: colors,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Podziałki i położenie punktów; wspólne dla rysowania i wskazywania.
class _ChartLayout {
  _ChartLayout({
    required this.lines,
    required this.window,
    required this.zones,
    required Size size,
    required this.labels,
    required this.scaler,
  }) {
    final visible = [
      for (final line in lines)
        for (
          var second = window.from.inSeconds;
          second <= window.to.inSeconds && second < line.beats.length;
          second++
        )
          if (line.beats[second] != HeartRateTrack.missing) line.beats[second],
    ];
    final (min, max) = visible.isEmpty
        ? (60, 180)
        : (visible.reduce(math.min), visible.reduce(math.max));
    low = (min / 10).floor() * 10;
    high = math.max((max / 10).ceil() * 10, low + 20);
    final height = text('0').height;
    final left = text('200').width + 8;
    // U góry miejsce na podpowiedź, a na dole na podpisy czasu.
    area = Rect.fromLTRB(
      left,
      height + 16,
      size.width - (zones == null ? 4 : text('Z5').width + 6),
      size.height - height - 6,
    );
  }

  final List<HeartRateLine> lines;
  final TimeRange window;
  final HeartRateZones? zones;
  final TextStyle labels;
  final TextScaler scaler;
  late final int low;
  late final int high;
  late final Rect area;

  TextPainter text(
    String text, {
    TextStyle? style,
    double maxWidth = double.infinity,
  }) =>
      TextPainter(
          text: TextSpan(text: text, style: style ?? labels),
          textScaler: scaler,
        )
        ..textDirection = TextDirection.ltr
        ..layout(maxWidth: maxWidth);

  double yOf(num beats) =>
      area.bottom - (beats - low) / (high - low) * area.height;

  double xOf(Duration moment) =>
      area.left +
      (moment - window.from).inMilliseconds /
          math.max(1, (window.to - window.from).inMilliseconds) *
          area.width;

  Duration momentAt(Offset position) {
    final share = ((position.dx - area.left) / area.width).clamp(0.0, 1.0);
    final seconds = (window.to - window.from).inSeconds * share;
    return window.from + Duration(seconds: seconds.round());
  }

  /// Wartości z linią siatki: granice stref albo okrągłe liczby.
  List<int> get gridValues {
    final limits = [
      if (zones case final zones?)
        for (final limit in [...zones.starts, zones.max])
          if (limit > low && limit < high) limit,
    ];
    if (limits.length > 1) return limits;
    final step = const [
      5,
      10,
      20,
      25,
      50,
    ].firstWhere((step) => (high - low) / step <= 4, orElse: () => 50);
    return [
      for (var value = (low / step).ceil() * step; value <= high; value += step)
        value,
    ];
  }

  /// Chwile z podpisem, co tyle samo, tak gęsto, jak pozwala szerokość.
  List<Duration> get ticks {
    final span = (window.to - window.from).inSeconds;
    final fitting = math.max(1, area.width ~/ (text('00:00').width + 22));
    final step = const [
      5,
      10,
      15,
      30,
      60,
      120,
      300,
      600,
      900,
      1200,
      1800,
    ].firstWhere((step) => span / step <= fitting, orElse: () => 3600);
    return [
      for (
        var second = (window.from.inSeconds / step).ceil() * step;
        second <= window.to.inSeconds;
        second += step
      )
        Duration(seconds: second),
    ];
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({
    required this.layout,
    required this.bands,
    required this.selection,
    required this.cursor,
    required this.cursorLabel,
    required this.colors,
  });

  final _ChartLayout layout;
  final List<ChartBand> bands;
  final TimeRange? selection;
  final Duration? cursor;
  final String? cursorLabel;
  final ColorScheme colors;

  Rect get _area => layout.area;

  @override
  void paint(Canvas canvas, Size size) {
    _paintBands(canvas);
    _paintGrid(canvas);
    _paintTimes(canvas, size);
    if (selection case final selection?) _paintSelection(canvas, selection);
    canvas
      ..save()
      ..clipRect(_area.inflate(2));
    for (final line in layout.lines) {
      _paintLine(canvas, line);
    }
    canvas.restore();
    if (cursor case final cursor?) _paintCursor(canvas, size, cursor);
  }

  void _paintBands(Canvas canvas) {
    final paint = Paint()..color = colors.onSurface.withValues(alpha: 0.07);
    for (final band in bands) {
      final left = math.max(_area.left, layout.xOf(band.from));
      final right = math.min(_area.right, layout.xOf(band.to));
      if (right <= left) continue;
      canvas.drawRect(
        Rect.fromLTRB(left, _area.top, right, _area.bottom),
        paint,
      );
      final label = layout.text(band.label);
      if (label.width + 4 <= right - left) {
        label.paint(
          canvas,
          Offset(
            (left + right - label.width) / 2,
            _area.top - label.height - 2,
          ),
        );
      }
    }
  }

  void _paintGrid(Canvas canvas) {
    final paint = Paint()
      ..color = colors.outlineVariant
      ..strokeWidth = 1;
    final taken = <double>[];
    void paintLabel(int value) {
      final y = layout.yOf(value);
      final label = layout.text('$value');
      if (taken.any((other) => (other - y).abs() < label.height)) return;
      taken.add(y);
      label.paint(canvas, Offset(0, y - label.height / 2));
    }

    final values = layout.gridValues;
    for (final value in values) {
      final y = layout.yOf(value);
      canvas.drawLine(Offset(_area.left, y), Offset(_area.right, y), paint);
      paintLabel(value);
    }
    canvas.drawLine(_area.bottomLeft, _area.bottomRight, paint);
    paintLabel(layout.low);
    paintLabel(layout.high);
    if (layout.zones case final zones?) _paintZoneNames(canvas, zones);
  }

  /// Nazwy stref z prawej strony, każda w połowie swojej wysokości.
  void _paintZoneNames(Canvas canvas, HeartRateZones zones) {
    for (var zone = 1; zone <= HeartRateZones.count; zone++) {
      final from = math.max(layout.low, zones.starts[zone - 1]);
      final to = zone == HeartRateZones.count
          ? layout.high
          : math.min(layout.high, zones.starts[zone]);
      final height = layout.yOf(from) - layout.yOf(to);
      final label = layout.text('Z$zone');
      if (from >= to || height < label.height) continue;
      label.paint(
        canvas,
        Offset(
          _area.right + 6,
          (layout.yOf(from) + layout.yOf(to) - label.height) / 2,
        ),
      );
    }
  }

  void _paintTimes(Canvas canvas, Size size) {
    for (final tick in layout.ticks) {
      final label = layout.text(formatClock(tick));
      final x = (layout.xOf(tick) - label.width / 2).clamp(
        0.0,
        math.max<double>(0, size.width - label.width),
      );
      label.paint(canvas, Offset(x, _area.bottom + 6));
    }
  }

  void _paintSelection(Canvas canvas, TimeRange selection) {
    final left = layout.xOf(selection.from).clamp(_area.left, _area.right);
    final right = layout.xOf(selection.to).clamp(_area.left, _area.right);
    canvas.drawRect(
      Rect.fromLTRB(left, _area.top, right, _area.bottom),
      Paint()..color = colors.secondary.withValues(alpha: 0.18),
    );
    final edge = Paint()
      ..color = colors.secondary
      ..strokeWidth = 2;
    for (final x in [left, right]) {
      canvas.drawLine(Offset(x, _area.top), Offset(x, _area.bottom), edge);
    }
  }

  void _paintLine(Canvas canvas, HeartRateLine line) {
    final path = Path();
    var isDrawing = false;
    // Po sekundzie zapasu z obu stron, żeby linia dochodziła do krawędzi.
    final last = math.min(
      line.beats.length - 1,
      layout.window.to.inSeconds + 1,
    );
    for (
      var second = math.max(0, layout.window.from.inSeconds - 1);
      second <= last;
      second++
    ) {
      final beats = line.beats[second];
      if (beats == HeartRateTrack.missing) {
        isDrawing = false;
        continue;
      }
      final x = layout.xOf(Duration(seconds: second));
      final y = layout.yOf(beats);
      isDrawing ? path.lineTo(x, y) : path.moveTo(x, y);
      isDrawing = true;
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = line.width
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  void _paintCursor(Canvas canvas, Size size, Duration cursor) {
    final x = layout.xOf(cursor);
    canvas.drawLine(
      Offset(x, _area.top),
      Offset(x, _area.bottom),
      Paint()
        ..color = colors.outline
        ..strokeWidth = 1,
    );
    for (final line in layout.lines) {
      final beats = line.beats.elementAtOrNull(cursor.inSeconds) ?? 0;
      if (beats == HeartRateTrack.missing) continue;
      final point = Offset(x, layout.yOf(beats));
      canvas
        ..drawCircle(point, 6, Paint()..color = colors.surfaceContainer)
        ..drawCircle(point, 4, Paint()..color = line.color);
    }
    _paintTooltip(canvas, size, x, cursorLabel!);
  }

  /// Dymek nad wykresem, przesunięty tak, żeby się w nim mieścił.
  void _paintTooltip(Canvas canvas, Size size, double x, String text) {
    const padding = EdgeInsets.symmetric(horizontal: 10, vertical: 5);
    final painter = layout.text(
      text,
      style: layout.labels.copyWith(
        color: colors.onInverseSurface,
        fontWeight: FontWeight.w600,
      ),
      maxWidth: size.width - padding.horizontal,
    );
    final width = painter.width + padding.horizontal;
    final left = (x - width / 2).clamp(
      0.0,
      math.max<double>(0, size.width - width),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left, 0, width, painter.height + padding.vertical),
        const Radius.circular(8),
      ),
      Paint()..color = colors.inverseSurface,
    );
    painter.paint(canvas, Offset(left + padding.left, padding.top));
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.layout.lines != layout.lines ||
      old.layout.window != layout.window ||
      old.layout.zones != layout.zones ||
      old.layout.area != layout.area ||
      old.layout.labels != layout.labels ||
      old.bands != bands ||
      old.selection != selection ||
      old.cursor != cursor ||
      old.cursorLabel != cursorLabel ||
      old.colors != colors;
}
