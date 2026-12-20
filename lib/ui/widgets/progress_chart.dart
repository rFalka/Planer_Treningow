import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/formatting.dart';
import '../formatting.dart';

/// Jeden punkt wykresu: wartość z jednego treningu.
typedef ChartPoint = ({DateTime date, double value});

/// Wykres liniowy ciężaru w czasie. Odległości między punktami odpowiadają
/// odstępom między treningami.
///
/// Najechanie kursorem albo dotknięcie pokazuje datę i dokładną wartość
/// najbliższego punktu, bo z osi da się ją odczytać tylko w przybliżeniu.
class ProgressChart extends StatefulWidget {
  const ProgressChart({
    super.key,
    required this.points,
    this.height = 200,
    this.describe = _kilograms,
  });

  /// Punkty od najstarszego.
  final List<ChartPoint> points;
  final double height;

  /// Wartość punktu w podpowiedzi, np. „139,4 kg”.
  final String Function(double value) describe;

  static String _kilograms(double value) => '${formatWeight(value)} kg';

  @override
  State<ProgressChart> createState() => _ProgressChartState();
}

class _ProgressChartState extends State<ProgressChart> {
  /// Punkt z podpowiedzią; `null`, gdy żadnego nie wskazano.
  int? _selected;

  @override
  void didUpdateWidget(ProgressChart old) {
    super.didUpdateWidget(old);
    if (old.points != widget.points) _selected = null;
  }

  void _pointAt(Offset position, Size size, TextStyle labels) {
    final layout = _ChartLayout(widget.points, size, labels);
    var nearest = 0;
    for (var index = 1; index < widget.points.length; index++) {
      if ((layout.offsetOf(index).dx - position.dx).abs() <
          (layout.offsetOf(nearest).dx - position.dx).abs()) {
        nearest = index;
      }
    }
    if (nearest != _selected) setState(() => _selected = nearest);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final labels = theme.textTheme.bodySmall!.copyWith(
      color: colors.onSurfaceVariant,
    );
    final points = widget.points;
    final first = points.first;
    final last = points.last;
    final selected = _selected;
    return Semantics(
      label:
          'Wykres od ${formatShortDate(first.date)} '
          'do ${formatShortDate(last.date)}, '
          'od ${widget.describe(first.value)} '
          'do ${widget.describe(last.value)}',
      child: ExcludeSemantics(
        child: SizedBox(
          height: widget.height,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = constraints.biggest;
              return MouseRegion(
                onHover: (event) => _pointAt(event.localPosition, size, labels),
                onExit: (_) => setState(() => _selected = null),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (details) =>
                      _pointAt(details.localPosition, size, labels),
                  onHorizontalDragUpdate: (details) =>
                      _pointAt(details.localPosition, size, labels),
                  child: CustomPaint(
                    size: size,
                    painter: _ChartPainter(
                      points: points,
                      line: colors.primary,
                      grid: colors.outlineVariant,
                      surface: colors.surfaceContainer,
                      tooltip: colors.inverseSurface,
                      onTooltip: colors.onInverseSurface,
                      labels: labels,
                      selected: selected,
                      selectedLabel: selected == null
                          ? null
                          : '${formatShortDate(points[selected].date)} · '
                                '${widget.describe(points[selected].value)}',
                      dateLabels: [
                        formatShortDate(first.date),
                        if (points.length > 1) formatShortDate(last.date),
                      ],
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

/// Podziałka i położenie punktów; wspólne dla rysowania i wskazywania.
class _ChartLayout {
  _ChartLayout(this.points, Size size, TextStyle labels) {
    final values = points.map((point) => point.value);
    scale = _scale(values.reduce(math.min), values.reduce(math.max));
    axisLabels = [
      for (
        var value = scale.low;
        value <= scale.high + 1e-9;
        value += scale.step
      )
        (value, _text(formatWeight(value), labels)),
    ];
    final left =
        axisLabels.map((label) => label.$2.width).reduce(math.max) + 10;
    final dateHeight = _text('0', labels).height + 8;
    // U góry miejsce na podpowiedź nad najwyższym punktem.
    area = Rect.fromLTRB(left, 30, size.width - 12, size.height - dateHeight);
  }

  final List<ChartPoint> points;
  late final ({double low, double high, double step}) scale;
  late final List<(double, TextPainter)> axisLabels;
  late final Rect area;

  static const _steps = [0.5, 1.0, 2.5, 5.0, 10.0, 20.0, 25.0, 50.0, 100.0];

  /// Podziałka osi: zaokrąglone wartości, najwyżej 4 linie.
  static ({double low, double high, double step}) _scale(
    double min,
    double max,
  ) {
    final span = math.max(max - min, 1.0);
    final step = _steps.firstWhere(
      (step) => span / step <= 3,
      orElse: () => _steps.last,
    );
    var low = (min / step).floor() * step;
    var high = (max / step).ceil() * step;
    if (high == low) {
      high += step;
      low = math.max(0, low - step);
    }
    return (low: low, high: high, step: step);
  }

  static TextPainter _text(String text, TextStyle style) =>
      TextPainter(
          text: TextSpan(text: text, style: style),
        )
        ..textDirection = TextDirection.ltr
        ..layout();

  double yOf(double value) =>
      area.bottom -
      (value - scale.low) / (scale.high - scale.low) * area.height;

  Offset offsetOf(int index) {
    final start = points.first.date.millisecondsSinceEpoch;
    final span = points.last.date.millisecondsSinceEpoch - start;
    final date = points[index].date.millisecondsSinceEpoch;
    final x = span == 0
        ? area.center.dx
        : area.left + (date - start) / span * area.width;
    return Offset(x, yOf(points[index].value));
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({
    required this.points,
    required this.line,
    required this.grid,
    required this.surface,
    required this.tooltip,
    required this.onTooltip,
    required this.labels,
    required this.dateLabels,
    this.selected,
    this.selectedLabel,
  });

  final List<ChartPoint> points;
  final Color line;
  final Color grid;
  final Color surface;
  final Color tooltip;
  final Color onTooltip;
  final TextStyle labels;
  final List<String> dateLabels;
  final int? selected;
  final String? selectedLabel;

  @override
  void paint(Canvas canvas, Size size) {
    final layout = _ChartLayout(points, size, labels);
    final area = layout.area;

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final (value, label) in layout.axisLabels) {
      final y = layout.yOf(value);
      canvas.drawLine(Offset(area.left, y), Offset(area.right, y), gridPaint);
      label.paint(canvas, Offset(0, y - label.height / 2));
    }

    final offsets = [
      for (var index = 0; index < points.length; index++)
        layout.offsetOf(index),
    ];
    final selectedOffset = switch (selected) {
      final index? => offsets[index],
      null => null,
    };
    if (selectedOffset != null) {
      canvas.drawLine(
        Offset(selectedOffset.dx, area.top),
        Offset(selectedOffset.dx, area.bottom),
        gridPaint,
      );
    }
    canvas.drawPath(
      Path()..addPolygon(offsets, false),
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    for (final offset in offsets) {
      canvas.drawCircle(offset, 5, Paint()..color = line);
      canvas.drawCircle(offset, 2.5, Paint()..color = surface);
    }

    final firstDate = _ChartLayout._text(dateLabels.first, labels);
    final firstX = points.length == 1
        ? area.center.dx - firstDate.width / 2
        : area.left;
    firstDate.paint(canvas, Offset(firstX, area.bottom + 6));
    if (dateLabels.length > 1) {
      final lastDate = _ChartLayout._text(dateLabels.last, labels);
      lastDate.paint(
        canvas,
        Offset(area.right - lastDate.width, area.bottom + 6),
      );
    }

    if (selectedOffset != null && selectedLabel != null) {
      canvas.drawCircle(selectedOffset, 7, Paint()..color = line);
      canvas.drawCircle(selectedOffset, 3.5, Paint()..color = surface);
      _paintTooltip(canvas, size, selectedOffset, selectedLabel!);
    }
  }

  /// Dymek nad punktem, przesunięty tak, żeby nie wychodził poza wykres.
  void _paintTooltip(Canvas canvas, Size size, Offset point, String text) {
    final painter = _ChartLayout._text(
      text,
      labels.copyWith(color: onTooltip, fontWeight: FontWeight.w600),
    );
    const padding = EdgeInsets.symmetric(horizontal: 10, vertical: 6);
    final width = painter.width + padding.horizontal;
    final height = painter.height + padding.vertical;
    final left = (point.dx - width / 2).clamp(0.0, size.width - width);
    final top = math.max(0.0, point.dy - height - 12);
    final box = RRect.fromRectAndRadius(
      Rect.fromLTWH(left, top, width, height),
      const Radius.circular(8),
    );
    canvas.drawRRect(box, Paint()..color = tooltip);
    painter.paint(canvas, Offset(left + padding.left, top + padding.top));
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.points != points ||
      old.selected != selected ||
      old.selectedLabel != selectedLabel ||
      old.line != line ||
      old.labels != labels;
}
