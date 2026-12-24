import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/language.dart';
import '../../domain/list_editing.dart';
import '../theme.dart';
import 'row_places.dart';

/// Wiersze, których kolejność zmienia się przez przytrzymanie i przesunięcie.
///
/// Leżą w zwykłej kolumnie formularza i przewijają się razem z nim, więc wiersz
/// da się przenieść także poza widoczną część ekranu. Mogą być zagnieżdżone:
/// przytrzymany odcinek przestawia się w swojej karcie, a karta na liście.
///
/// Gotowa lista z Fluttera się tu nie nadaje, bo wysokiego elementu nie da się
/// w niej przenieść nad niższy.
class DraggableRows<T> extends StatelessWidget {
  const DraggableRows({
    super.key,
    required this.items,
    required this.idOf,
    required this.onChanged,
    required this.itemBuilder,
    this.spacing = 8,
    this.radius = fieldRadius,
  });

  final List<T> items;

  /// Co odróżnia element od innych, także po zmianie jego treści.
  final Object Function(T item) idOf;

  /// Lista w nowej kolejności.
  final ValueChanged<List<T>> onChanged;
  final Widget Function(BuildContext context, int index) itemBuilder;
  final double spacing;

  /// Zaokrąglenie przenoszonego wiersza.
  final double radius;

  @override
  Widget build(BuildContext context) => _DragArea(
    ids: [for (final item in items) idOf(item)],
    spacing: spacing,
    radius: radius,
    onMoved: (from, to) => onChanged(items.withMoved(from, to)),
    children: [
      for (var index = 0; index < items.length; index++)
        itemBuilder(context, index),
    ],
  );
}

/// Ruch palca i rozsuwanie się wierszy. Osobno od [DraggableRows], żeby
/// przesuwanie nie budowało od nowa zawartości wierszy.
class _DragArea extends StatefulWidget {
  const _DragArea({
    required this.ids,
    required this.spacing,
    required this.radius,
    required this.onMoved,
    required this.children,
  });

  final List<Object> ids;
  final double spacing;
  final double radius;
  final void Function(int from, int to) onMoved;
  final List<Widget> children;

  @override
  State<_DragArea> createState() => _DragAreaState();
}

class _DragAreaState extends State<_DragArea>
    with SingleTickerProviderStateMixin {
  static const _duration = Duration(milliseconds: 200);

  /// Jak daleko od krawędzi ekranu palec zaczyna go przewijać.
  static const _edge = 50.0;

  final _column = GlobalKey();

  /// Odstawianie puszczonego wiersza na jego nowe miejsce.
  late final AnimationController _settling;

  /// Rozpoznają gest palca [_pointer]: jeden za uchwyt, drugi za cały wiersz.
  final _recognizers = <MultiDragGestureRecognizer>[];
  int? _pointer;

  /// `null`, gdy żaden wiersz nie jest podniesiony.
  RowPlaces? _places;
  double _offset = 0;
  int _target = 0;
  Offset _start = Offset.zero;
  Offset _finger = Offset.zero;

  ScrollPosition? _scroll;
  double _startPixels = 0;
  EdgeDraggingAutoScroller? _scroller;

  @override
  void initState() {
    super.initState();
    _settling = AnimationController(vsync: this, duration: _duration)
      ..addListener(() => setState(() {}))
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _finish();
      });
  }

  @override
  void didUpdateWidget(_DragArea old) {
    super.didUpdateWidget(old);
    if (!listEquals(widget.ids, old.ids)) _reset();
  }

  @override
  void dispose() {
    _reset();
    _forgetRecognizers();
    _settling.dispose();
    super.dispose();
  }

  void _forgetRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  /// Zaczyna rozpoznawać przesuwanie wiersza [index]. Za uchwyt rusza od
  /// razu, a w innym miejscu dopiero po przytrzymaniu.
  void _listen(int index, PointerDownEvent event, {required bool isHandle}) {
    if (_places != null) return;
    if (event.pointer != _pointer) _forgetRecognizers();
    _pointer = event.pointer;
    _recognizers.add(
      (isHandle
            ? ImmediateMultiDragGestureRecognizer(debugOwner: this)
            : DelayedMultiDragGestureRecognizer(debugOwner: this))
        ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context)
        ..onStart = ((position) {
          if (!isHandle) Feedback.forLongPress(context);
          return _lift(index, position);
        })
        ..addPointer(event),
    );
  }

  Drag? _lift(int index, Offset position) {
    if (!mounted || _places != null) return null;
    final column =
        _column.currentContext!.findRenderObject()! as _RenderLiftingColumn;
    final scrollable = Scrollable.maybeOf(context);
    if (scrollable != null) {
      _scroll = scrollable.position..addListener(_follow);
      _startPixels = scrollable.position.pixels;
      _scroller = EdgeDraggingAutoScroller(
        scrollable,
        onScrollViewScrolled: _scrollAtEdge,
        velocityScalar: 30,
      );
    }
    setState(() {
      _places = RowPlaces(column.rows, lifted: index, spacing: widget.spacing);
      _offset = 0;
      _target = index;
      _start = _finger = position;
    });
    return _RowDrag(this);
  }

  /// Ile palec przejechał po liście, licząc też jej przewinięcie.
  double get _travelled =>
      _finger.dy -
      _start.dy +
      (_scroll == null ? 0 : _scroll!.pixels - _startPixels);

  void _follow() {
    final places = _places;
    if (places == null || _settling.isAnimating) return;
    setState(() {
      _offset = places.within(_travelled);
      _target = places.targetAt(_offset);
    });
  }

  void _moveTo(Offset position) {
    _finger = position;
    _follow();
    _scrollAtEdge();
  }

  /// Przewija ekran, gdy palec jest przy jego krawędzi, a wiersz nie dojechał
  /// jeszcze do końca listy.
  void _scrollAtEdge() {
    final places = _places;
    if (places == null) return;
    if (places.within(_travelled) != _travelled) {
      _scroller?.stopAutoScroll();
      return;
    }
    // Liczy się tylko krawędź, do której palec jedzie, bo podnieść można
    // także wiersz, który stoi przy samej krawędzi.
    final moved = _finger.dy - _start.dy;
    _scroller?.startAutoScrollIfNecessary(
      Rect.fromLTRB(
        _finger.dx,
        _finger.dy - (moved < 0 ? _edge : 0),
        _finger.dx + 1,
        _finger.dy + (moved > 0 ? _edge : 0),
      ),
    );
  }

  void _drop({required bool isCancelled}) {
    if (_places == null) return;
    _scroller?.stopAutoScroll();
    if (isCancelled) _target = _places!.lifted;
    _settling.forward(from: 0);
  }

  void _finish() {
    final places = _places;
    if (places == null) return;
    final target = _target;
    setState(_reset);
    if (target != places.lifted) widget.onMoved(places.lifted, target);
  }

  void _reset() {
    _scroller?.stopAutoScroll();
    _scroll?.removeListener(_follow);
    _scroller = null;
    _scroll = null;
    _places = null;
    _settling.stop();
  }

  double _offsetOf(int index) {
    final places = _places;
    if (places == null) return 0;
    if (index != places.lifted) return places.shiftOf(index, target: _target);
    if (!_settling.isAnimating) return _offset;
    final progress = Curves.easeOut.transform(_settling.value);
    return _offset + (places.offsetAt(_target) - _offset) * progress;
  }

  @override
  Widget build(BuildContext context) => _LiftingColumn(
    key: _column,
    spacing: widget.spacing,
    lifted: _places?.lifted,
    children: [
      for (final (index, child) in widget.children.indexed)
        KeyedSubtree(
          key: ValueKey(widget.ids[index]),
          child: _row(context, index, child),
        ),
    ],
  );

  Widget _row(BuildContext context, int index, Widget child) {
    final isLifted = index == _places?.lifted;
    return Semantics(
      container: true,
      // Z czytnikiem ekranu nie da się przytrzymać i przesunąć.
      customSemanticsActions: {
        if (index > 0)
          CustomSemanticsAction(label: tr('Przesuń wyżej', 'Move up')): () =>
              widget.onMoved(index, index - 1),
        if (index < widget.children.length - 1)
          CustomSemanticsAction(label: tr('Przesuń niżej', 'Move down')): () =>
              widget.onMoved(index, index + 1),
      },
      child: TweenAnimationBuilder(
        tween: Tween<double>(end: _offsetOf(index)),
        // Podniesiony jedzie za palcem, a po odstawieniu wszystkie są od razu
        // na swoich miejscach.
        duration: _places == null || isLifted ? Duration.zero : _duration,
        curve: Curves.easeOut,
        builder: (_, offset, child) =>
            Transform.translate(offset: Offset(0, offset), child: child),
        child: Listener(
          onPointerDown: (event) => _listen(index, event, isHandle: false),
          child: _RowScope(
            area: this,
            index: index,
            child: DecoratedBox(
              decoration: isLifted
                  ? BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(widget.radius),
                      boxShadow: kElevationToShadow[8],
                    )
                  : const BoxDecoration(),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _RowDrag extends Drag {
  _RowDrag(this._area);

  final _DragAreaState _area;

  @override
  void update(DragUpdateDetails details) =>
      _area._moveTo(details.globalPosition);

  @override
  void end(DragEndDetails details) => _area._drop(isCancelled: false);

  @override
  void cancel() => _area._drop(isCancelled: true);
}

/// Mówi uchwytowi, który wiersz przesuwa.
class _RowScope extends InheritedWidget {
  const _RowScope({
    required this.area,
    required this.index,
    required super.child,
  });

  final _DragAreaState area;
  final int index;

  @override
  bool updateShouldNotify(_RowScope old) => false;
}

/// Kolumna, w której podniesiony wiersz rysuje się nad pozostałymi.
class _LiftingColumn extends Column {
  const _LiftingColumn({
    super.key,
    required this.lifted,
    super.spacing,
    super.children,
  }) : super(
         mainAxisSize: MainAxisSize.min,
         crossAxisAlignment: CrossAxisAlignment.stretch,
       );

  final int? lifted;

  @override
  RenderFlex createRenderObject(BuildContext context) =>
      _RenderLiftingColumn(textDirection: getEffectiveTextDirection(context))
        ..spacing = spacing
        ..lifted = lifted;

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderLiftingColumn renderObject,
  ) {
    super.updateRenderObject(context, renderObject);
    renderObject.lifted = lifted;
  }
}

class _RenderLiftingColumn extends RenderFlex {
  _RenderLiftingColumn({super.textDirection})
    : super(
        direction: Axis.vertical,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
      );

  int? _lifted;

  set lifted(int? value) {
    if (value == _lifted) return;
    _lifted = value;
    markNeedsPaint();
  }

  static Offset _placeOf(RenderBox child) =>
      (child.parentData! as FlexParentData).offset;

  /// Miejsca wierszy bez przesunięć.
  List<({double top, double height})> get rows => [
    for (final child in getChildrenAsList())
      (top: _placeOf(child).dy, height: child.size.height),
  ];

  @override
  void defaultPaint(PaintingContext context, Offset offset) {
    final children = getChildrenAsList();
    final lifted = _lifted;
    if (lifted != null) children.add(children.removeAt(lifted));
    for (final child in children) {
      context.paintChild(child, _placeOf(child) + offset);
    }
  }
}

/// Krzyżyk na końcu wiersza.
class RemoveButton extends StatelessWidget {
  const RemoveButton({super.key, required this.label, required this.onPressed});

  /// Nazwa usuwanego wiersza dla czytnika ekranu.
  final String label;
  final VoidCallback onPressed;

  static const width = 40.0;
  static const _size = Size(width, 50);

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPressed,
    tooltip: tr('Usuń: $label', 'Remove: $label'),
    iconSize: 20,
    style: IconButton.styleFrom(
      fixedSize: _size,
      minimumSize: _size,
      padding: EdgeInsets.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    icon: const Icon(Icons.close_rounded),
  );
}

/// Uchwyt, za który wiersz przesuwa się od razu, bez przytrzymania.
class DragHandle extends StatelessWidget {
  const DragHandle({super.key});

  static const width = 30.0;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (event) {
      final row = context.getInheritedWidgetOfExactType<_RowScope>();
      row?.area._listen(row.index, event, isHandle: true);
    },
    child: Padding(
      padding: const EdgeInsets.fromLTRB(0, 13, width - 24, 13),
      child: Icon(
        Icons.drag_handle_rounded,
        semanticLabel: tr('Przestaw', 'Reorder'),
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}
