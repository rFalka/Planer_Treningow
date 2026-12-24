import 'dart:math' as math;

/// Miejsca wierszy z chwili, gdy jeden z nich podniesiono, i to, jak układają
/// się pozostałe, kiedy jedzie za palcem.
///
/// Wiersze mogą mieć różną wysokość. Podniesiony wyprzedza sąsiada, gdy jego
/// brzeg minie połowę sąsiada, więc wysoki element da się przenieść nad niski
/// i odwrotnie.
class RowPlaces {
  RowPlaces(
    Iterable<({double top, double height})> rows, {
    required this.lifted,
    required this.spacing,
  }) : _rows = List.unmodifiable(rows);

  final List<({double top, double height})> _rows;

  /// Numer podniesionego wiersza.
  final int lifted;

  /// Odstęp między wierszami.
  final double spacing;

  double _bottom(int index) => _rows[index].top + _rows[index].height;

  double _middle(int index) => _rows[index].top + _rows[index].height / 2;

  /// Przesunięcie [offset] ograniczone do listy, bo poza nią nie ma miejsca.
  double within(double offset) => offset.clamp(
    math.min(0, _rows.first.top - _rows[lifted].top),
    math.max(0, _bottom(_rows.length - 1) - _bottom(lifted)),
  );

  /// Miejsce na liście dla wiersza, który odjechał o [offset].
  int targetAt(double offset) {
    var target = lifted;
    if (offset < 0) {
      final top = _rows[lifted].top + offset;
      while (target > 0 && top < _middle(target - 1)) {
        target--;
      }
    } else {
      final bottom = _bottom(lifted) + offset;
      while (target < _rows.length - 1 && bottom > _middle(target + 1)) {
        target++;
      }
    }
    return target;
  }

  /// O ile rozsuwa się wiersz [index], gdy podniesiony ma trafić na [target].
  double shiftOf(int index, {required int target}) {
    final gap = _rows[lifted].height + spacing;
    if (index >= target && index < lifted) return gap;
    if (index <= target && index > lifted) return -gap;
    return 0;
  }

  /// Przesunięcie, przy którym podniesiony wiersz stoi na miejscu [target].
  double offsetAt(int target) => target < lifted
      ? _rows[target].top - _rows[lifted].top
      : _bottom(target) - _bottom(lifted);
}
