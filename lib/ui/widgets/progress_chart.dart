import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/formatting.dart';
import '../formatting.dart';

/// Jeden punkt wykresu: wartość z jednego treningu.
typedef ChartPoint = ({DateTime date, double value});

/// Wykres liniowy ciężaru w czasie. Odległości między punktami odpowiadają
/// odstępom między treningami.
class ProgressChart extends StatelessWidget {
  const ProgressChart({super.key, required this.points, this.height = 200});

  /// Punkty od najstarszego.
  final List<ChartPoint> points;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final labels = theme.textTheme.bodySmall!.copyWith(
      color: colors.onSurfaceVariant,
    );
    final first = points.first;
    final last = points.last;
    return Semantics(
      label:
          'Wykres od ${formatShortDate(first.date)} '
          'do ${formatShortDate(last.date)}, '
          'od ${formatEstimatedWeight(first.value)} '
          'do ${formatEstimatedWeight(last.value)} kg',
      child: ExcludeSemantics(
        child: SizedBox(
          height: height,
          child: CustomPaint(
            size: Size.infinite,
            painter: _ChartPainter(
              points: points,
              line: colors.primary,
              grid: colors.outlineVariant,
              surface: colors.surfaceContainer,
              labels: labels,
              dateLabels: [
                formatShortDate(first.date),
                if (points.length > 1) formatShortDate(last.date),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({
    required this.points,
    required this.line,
    required this.grid,
    required this.surface,
    required this.labels,
    required this.dateLabels,
  });

  final List<ChartPoint> points;
  final Color line;
  final Color grid;
  final Color surface;
  final TextStyle labels;
  final List<String> dateLabels;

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

  TextPainter _text(String text) =>
      TextPainter(
          text: TextSpan(text: text, style: labels),
        )
        ..textDirection = TextDirection.ltr
        ..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final values = points.map((point) => point.value);
    final scale = _scale(values.reduce(math.min), values.reduce(math.max));

    // Miejsce na podpisy: ciężary po lewej, daty na dole.
    final axisLabels = [
      for (
        var value = scale.low;
        value <= scale.high + 1e-9;
        value += scale.step
      )
        (value, _text(formatWeight(value))),
    ];
    final left =
        axisLabels.map((label) => label.$2.width).reduce(math.max) + 10;
    final dateHeight = _text('0').height + 8;
    final area = Rect.fromLTRB(
      left,
      8,
      size.width - 12,
      size.height - dateHeight,
    );

    double yOf(double value) =>
        area.bottom -
        (value - scale.low) / (scale.high - scale.low) * area.height;

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final (value, label) in axisLabels) {
      final y = yOf(value);
      canvas.drawLine(Offset(area.left, y), Offset(area.right, y), gridPaint);
      label.paint(canvas, Offset(0, y - label.height / 2));
    }

    final start = points.first.date.millisecondsSinceEpoch;
    final span = points.last.date.millisecondsSinceEpoch - start;
    double xOf(DateTime date) => span == 0
        ? area.center.dx
        : area.left + (date.millisecondsSinceEpoch - start) / span * area.width;

    final offsets = [
      for (final point in points) Offset(xOf(point.date), yOf(point.value)),
    ];
    final path = Path()..addPolygon(offsets, false);
    canvas.drawPath(
      path,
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

    final firstDate = _text(dateLabels.first);
    final firstX = points.length == 1
        ? area.center.dx - firstDate.width / 2
        : area.left;
    firstDate.paint(canvas, Offset(firstX, area.bottom + 6));
    if (dateLabels.length > 1) {
      final lastDate = _text(dateLabels.last);
      lastDate.paint(
        canvas,
        Offset(area.right - lastDate.width, area.bottom + 6),
      );
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.points != points || old.line != line || old.labels != labels;
}
