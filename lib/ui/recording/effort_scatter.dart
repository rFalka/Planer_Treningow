import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/recording/efficiency.dart';
import '../widgets/chart_axis.dart';

/// Tętno przy różnym tempie albo mocy: każdy punkt to minuta albo interwał.
///
/// Im później w treningu, tym ciemniejszy punkt, więc widać, czy przy tej
/// samej pracy serce bije coraz szybciej.
class EffortScatter extends StatefulWidget {
  const EffortScatter({
    super.key,
    required this.points,
    required this.axis,
    required this.colorOf,
    required this.describe,
    required this.semanticsLabel,
    this.isNumbered = false,
  });

  final List<EffortPoint> points;

  /// Oś pozioma: tempo, moc albo kroki.
  final ValueAxis axis;
  final Color Function(EffortPoint point) colorOf;

  /// Tekst podpowiedzi dla punktu.
  final String Function(EffortPoint point) describe;
  final String semanticsLabel;

  /// Czy przy punktach są numery interwałów.
  final bool isNumbered;

  @override
  State<EffortScatter> createState() => _EffortScatterState();
}

class _EffortScatterState extends State<EffortScatter> {
  int? _selected;

  @override
  void didUpdateWidget(EffortScatter old) {
    super.didUpdateWidget(old);
    if (old.points != widget.points) _selected = null;
  }

  void _point(_ScatterLayout layout, Offset position) {
    var best = 0;
    for (var index = 1; index < layout.positions.length; index++) {
      if ((layout.positions[index] - position).distance <
          (layout.positions[best] - position).distance) {
        best = index;
      }
    }
    if (best != _selected) setState(() => _selected = best);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labels = theme.textTheme.bodySmall!.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Semantics(
      label: widget.semanticsLabel,
      child: ExcludeSemantics(
        child: SizedBox(
          height: 220,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final layout = _ScatterLayout(
                points: widget.points,
                axis: widget.axis,
                size: constraints.biggest,
                labels: labels,
                scaler: MediaQuery.textScalerOf(context)
                    .clamp(maxScaleFactor: 1.3),
              );
              return MouseRegion(
                onHover: (event) => _point(layout, event.localPosition),
                onExit: (_) => setState(() => _selected = null),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (details) => _point(layout, details.localPosition),
                  child: CustomPaint(
                    size: constraints.biggest,
                    painter: _ScatterPainter(
                      layout: layout,
                      colors: [
                        for (final point in widget.points)
                          widget.colorOf(point),
                      ],
                      isNumbered: widget.isNumbered,
                      selected: _selected,
                      tooltip: switch (_selected) {
                        final index? => widget.describe(widget.points[index]),
                        null => null,
                      },
                      scheme: theme.colorScheme,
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
class _ScatterLayout {
  _ScatterLayout({
    required this.points,
    required this.axis,
    required Size size,
    required this.labels,
    required this.scaler,
  }) {
    final (left, right) = axis.rangeOf([
      for (final point in points) point.output,
    ]);
    final (bottom, top) = beats.rangeOf([
      for (final point in points) point.beats,
    ]);
    outputs = (left, right);
    heights = (bottom, top);
    final height = text('0').height;
    area = Rect.fromLTRB(
      text('200').width + 8,
      height + 14,
      size.width - 8,
      size.height - height - 6,
    );
  }

  final List<EffortPoint> points;
  final ValueAxis axis;
  static const beats = HeartRateAxis();
  final TextStyle labels;
  final TextScaler scaler;
  late final (double, double) outputs;
  late final (double, double) heights;
  late final Rect area;

  late final List<Offset> positions = [
    for (final point in points) Offset(xOf(point.output), yOf(point.beats)),
  ];

  double xOf(double output) =>
      area.left +
      (output - outputs.$1) / (outputs.$2 - outputs.$1) * area.width;

  double yOf(double value) =>
      area.bottom -
      (value - heights.$1) / (heights.$2 - heights.$1) * area.height;

  TextPainter text(String text, {TextStyle? style}) =>
      TextPainter(
          text: TextSpan(text: text, style: style ?? labels),
          textScaler: scaler,
        )
        ..textDirection = TextDirection.ltr
        ..layout();
}

class _ScatterPainter extends CustomPainter {
  _ScatterPainter({
    required this.layout,
    required this.colors,
    required this.isNumbered,
    required this.selected,
    required this.tooltip,
    required this.scheme,
  });

  final _ScatterLayout layout;
  final List<Color> colors;
  final bool isNumbered;
  final int? selected;
  final String? tooltip;
  final ColorScheme scheme;

  @override
  void paint(Canvas canvas, Size size) {
    final area = layout.area;
    final grid = Paint()
      ..color = scheme.outlineVariant
      ..strokeWidth = 1;
    final (bottom, top) = layout.heights;
    for (final value in _ScatterLayout.beats.ticks(bottom, top, 4)) {
      final y = layout.yOf(value);
      canvas.drawLine(Offset(area.left, y), Offset(area.right, y), grid);
      final label = layout.text('${value.round()}');
      label.paint(
        canvas,
        Offset(area.left - 8 - label.width, y - label.height / 2),
      );
    }
    canvas.drawLine(area.bottomLeft, area.bottomRight, grid);
    final (left, right) = layout.outputs;
    final fitting = math.max(
      1,
      area.width ~/ (layout.text(layout.axis.widest).width + 24),
    );
    for (final value in layout.axis.ticks(left, right, fitting)) {
      final label = layout.text(layout.axis.label(value));
      final x = (layout.xOf(value) - label.width / 2).clamp(
        0.0,
        size.width - label.width,
      );
      label.paint(canvas, Offset(x, area.bottom + 6));
    }
    for (final (index, position) in layout.positions.indexed) {
      final radius = index == selected ? 7.0 : 5.0;
      canvas
        // Obwódka w kolorze karty oddziela punkty, które na siebie nachodzą.
        ..drawCircle(
          position,
          radius + 1.5,
          Paint()..color = scheme.surfaceContainer,
        )
        ..drawCircle(position, radius, Paint()..color = colors[index]);
      if (!isNumbered) continue;
      final label = layout.text('${layout.points[index].order + 1}');
      label.paint(
        canvas,
        position + Offset(-label.width / 2, -radius - label.height - 2),
      );
    }
    if ((selected, tooltip) case (final index?, final text?)) {
      _paintTooltip(canvas, size, layout.positions[index].dx, text);
    }
  }

  void _paintTooltip(Canvas canvas, Size size, double x, String text) {
    const padding = EdgeInsets.symmetric(horizontal: 10, vertical: 5);
    final painter = layout.text(
      text,
      style: layout.labels.copyWith(
        color: scheme.onInverseSurface,
        fontWeight: FontWeight.w600,
      ),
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
      Paint()..color = scheme.inverseSurface,
    );
    painter.paint(canvas, Offset(left + padding.left, padding.top));
  }

  @override
  bool shouldRepaint(_ScatterPainter old) =>
      old.layout.points != layout.points ||
      old.layout.area != layout.area ||
      old.layout.labels != layout.labels ||
      old.selected != selected ||
      old.scheme != scheme;
}
