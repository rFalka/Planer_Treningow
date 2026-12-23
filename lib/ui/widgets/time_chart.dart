import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:material_ui/material_ui.dart';

import '../../domain/time_range.dart';
import 'chart_axis.dart';

export '../../domain/time_range.dart' show TimeRange;

/// Jedna linia: wartości w kolejnych sekundach od zera na osi. Które z nich
/// znaczą „bez pomiaru”, mówi oś wykresu.
typedef ChartLine = ({List<num> values, Color color, double width});

/// Najdłuższe podpisy z lewej i z prawej strony wykresu.
typedef ChartMargins = ({String left, String right});

/// Tło fragmentu, np. interwału; [label] stoi nad nim, jeśli się mieści.
typedef ChartBand = ({Duration from, Duration to, String label});

/// Wykres czegoś, co zegarek mierzy co sekundę.
///
/// Najechanie kursorem albo dotknięcie wskazuje chwilę: pokazuje podpowiedź
/// albo, z [onPointed], przekazuje ją dalej, np. do kilku wykresów naraz.
/// Z [onSelected] przeciągnięcie w bok zaznacza fragment.
class TimeChart extends StatefulWidget {
  const TimeChart({
    super.key,
    required this.lines,
    required this.axis,
    required this.window,
    required this.semanticsLabel,
    this.positions = const TimeAxis(),
    this.describe,
    this.bands = const [],
    this.height = 170,
    this.selection,
    this.onSelected,
    this.pointed,
    this.onPointed,
    this.margins,
  }) : assert(describe != null || onPointed != null);

  /// Linie od spodu; ostatnia jest na wierzchu.
  final List<ChartLine> lines;

  /// Oś pionowa.
  final ValueAxis axis;

  /// Oś pozioma.
  final PositionAxis positions;

  /// Widoczna część osi poziomej.
  final TimeRange window;

  /// Tekst podpowiedzi dla chwili na osi; `null`, gdy wartość pokazuje coś
  /// poza wykresem.
  final String Function(Duration moment)? describe;
  final String semanticsLabel;
  final List<ChartBand> bands;
  final double height;
  final TimeRange? selection;

  /// Wywoływane w trakcie zaznaczania; `null` znosi zaznaczenie.
  final ValueChanged<TimeRange?>? onSelected;

  /// Chwila wskazana na innym wykresie; liczy się tylko z [onPointed].
  final Duration? pointed;

  /// Wywoływane, gdy ktoś wskaże chwilę; `null`, gdy przestanie.
  final ValueChanged<Duration?>? onPointed;

  /// Miejsce na podpisy po bokach. Wspólne wyrównuje wykresy, które stoją
  /// jeden pod drugim; `null` zostawia tyle, ile potrzebuje ten jeden.
  final ChartMargins? margins;

  @override
  State<TimeChart> createState() => _TimeChartState();
}

class _TimeChartState extends State<TimeChart> {
  /// Chwila wskazana na tym wykresie; `null`, gdy żadnej.
  Duration? _own;

  Duration? get _cursor => widget.onPointed == null ? _own : widget.pointed;

  /// Początek zaznaczania i to, co do tej pory zaznaczono. [TimeChart]
  /// dostaje zaznaczenie dopiero w następnej klatce.
  Duration? _dragFrom;
  TimeRange? _dragged;

  /// Krótsze zaznaczenie to przypadkowe drgnięcie palca.
  static const _shortest = Duration(seconds: 5);

  @override
  void didUpdateWidget(TimeChart old) {
    super.didUpdateWidget(old);
    if (old.window != widget.window) _own = null;
  }

  void _point(Duration? moment) {
    if (moment == _cursor) return;
    setState(() => _own = moment);
    widget.onPointed?.call(moment);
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
                axis: widget.axis,
                positions: widget.positions,
                window: widget.window,
                size: constraints.biggest,
                labels: labels,
                hasTooltip: widget.describe != null,
                margins: widget.margins ?? marginsFor([widget.axis]),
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
                        final moment? => widget.describe?.call(moment),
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

/// Podpisy, na które musi starczyć miejsca przy wszystkich osiach [axes].
ChartMargins marginsFor(Iterable<ValueAxis> axes) {
  var left = '';
  var right = '';
  for (final axis in axes) {
    if (axis.widest.length > left.length) left = axis.widest;
    for (final band in axis.bands) {
      if (band.name.length > right.length) right = band.name;
    }
  }
  return (left: left, right: right);
}

/// Podziałki i położenie punktów; wspólne dla rysowania i wskazywania.
class _ChartLayout {
  _ChartLayout({
    required this.lines,
    required this.axis,
    required this.positions,
    required this.window,
    required Size size,
    required this.labels,
    required this.scaler,
    required bool hasTooltip,
    required ChartMargins margins,
  }) {
    final (lowest, highest) = axis.rangeOf([
      for (final line in lines)
        for (
          var second = window.from.inSeconds;
          second <= window.to.inSeconds && second < line.values.length;
          second++
        )
          if (!axis.isMissing(line.values[second])) line.values[second],
    ]);
    low = lowest;
    high = highest;
    final height = text('0').height;
    final left = text(margins.left).width + 8;
    // U góry miejsce na podpowiedź albo numery interwałów, a na dole na
    // podpisy czasu.
    area = Rect.fromLTRB(
      left,
      height + (hasTooltip ? 16 : 6),
      size.width - (margins.right.isEmpty ? 4 : text(margins.right).width + 6),
      size.height - height - 6,
    );
  }

  final List<ChartLine> lines;
  final ValueAxis axis;
  final PositionAxis positions;
  final TimeRange window;
  final TextStyle labels;
  final TextScaler scaler;
  late final double low;
  late final double high;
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

  double yOf(num value) =>
      area.bottom - (value - low) / (high - low) * area.height;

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

  /// Wartości z linią siatki, najwyżej tyle, ile podpisów zmieści się nad
  /// sobą.
  late final List<double> gridValues = axis.ticks(
    low,
    high,
    math.max(1, area.height ~/ (text('0').height * 1.5)),
  );

  /// Chwile z podpisem, co tyle samo, tak gęsto, jak pozwala szerokość.
  List<Duration> get ticks {
    final span = (window.to - window.from).inSeconds;
    final fitting = math.max(
      1,
      area.width ~/ (text(positions.widest(window)).width + 22),
    );
    final step = positions.steps.firstWhere(
      (step) => span / step <= fitting,
      orElse: () => positions.steps.last,
    );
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
    void paintLabel(double value) {
      final y = layout.yOf(value);
      final label = layout.text(layout.axis.label(value));
      if (taken.any((other) => (other - y).abs() < label.height)) return;
      taken.add(y);
      label.paint(
        canvas,
        Offset(_area.left - 8 - label.width, y - label.height / 2),
      );
    }

    for (final value in layout.gridValues) {
      final y = layout.yOf(value);
      canvas.drawLine(Offset(_area.left, y), Offset(_area.right, y), paint);
      paintLabel(value);
    }
    canvas.drawLine(_area.bottomLeft, _area.bottomRight, paint);
    if (layout.axis.labelsEdges) {
      paintLabel(layout.low);
      paintLabel(layout.high);
    }
    _paintAxisBands(canvas);
  }

  /// Nazwy części osi pionowej, np. stref, z prawej strony, każda w połowie
  /// swojej wysokości.
  void _paintAxisBands(Canvas canvas) {
    for (final band in layout.axis.bands) {
      final from = math.max(layout.low, band.from);
      final to = math.min(layout.high, band.to);
      final height = layout.yOf(from) - layout.yOf(to);
      final label = layout.text(band.name);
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
      final label = layout.text(layout.positions.label(tick, layout.window));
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

  void _paintLine(Canvas canvas, ChartLine line) {
    final path = Path();
    var isDrawing = false;
    // Po sekundzie zapasu z obu stron, żeby linia dochodziła do krawędzi.
    final first = math.max(0, layout.window.from.inSeconds - 1);
    final last = math.min(
      line.values.length - 1,
      layout.window.to.inSeconds + 1,
    );
    // W długim zapisie na piksel wypada kilka sekund. Rysuje się wtedy ich
    // średnią, bo reszty i tak nie widać, a wykres reaguje od razu.
    final step = math.max(1, (last - first) ~/ (_area.width * 2));
    for (var second = first; second <= last; second += step) {
      var sum = 0.0, count = 0;
      for (var next = second; next < second + step && next <= last; next++) {
        final value = line.values[next];
        if (layout.axis.isMissing(value)) continue;
        sum += value;
        count++;
      }
      if (count == 0) {
        isDrawing = false;
        continue;
      }
      final x = layout.xOf(Duration(seconds: second + (step - 1) ~/ 2));
      final y = layout.yOf(sum / count);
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
      final value = line.values.elementAtOrNull(cursor.inSeconds);
      if (value == null || layout.axis.isMissing(value)) continue;
      final point = Offset(x, layout.yOf(value));
      canvas
        ..drawCircle(point, 6, Paint()..color = colors.surfaceContainer)
        ..drawCircle(point, 4, Paint()..color = line.color);
    }
    if (cursorLabel case final label?) _paintTooltip(canvas, size, x, label);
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
      old.layout.axis != layout.axis ||
      old.layout.area != layout.area ||
      old.layout.labels != layout.labels ||
      old.bands != bands ||
      old.selection != selection ||
      old.cursor != cursor ||
      old.cursorLabel != cursorLabel ||
      old.colors != colors;
}
