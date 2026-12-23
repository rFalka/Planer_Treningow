import 'dart:math' as math;

import 'errors.dart';
import 'language.dart';
import 'set_result.dart';

/// Różna liczba serii na stronę, np. prawa 3 i lewa 2, gdy jedna strona jest
/// słabsza.
///
/// Najpierw idą serie wspólne, po jednej na każdą stronę, a na koniec
/// pozostałe, już samą stroną, która ma ich więcej.
class SideSets {
  SideSets({required this.left, required this.right}) {
    if (left < 1 || right < 1) {
      throw ValidationException(
        tr(
          'Każda strona musi mieć co najmniej 1 serię.',
          'Each side needs at least 1 set.',
        ),
      );
    }
    if (left == right) {
      throw ValidationException(
        tr(
          'Strony mają tyle samo serii.',
          'Both sides have the same number of sets.',
        ),
      );
    }
  }

  /// `null`, gdy strony mają tyle samo serii.
  static SideSets? orNull({required int left, required int right}) =>
      left == right ? null : SideSets(left: left, right: right);

  final int left;
  final int right;

  int of(Side side) => side == Side.left ? left : right;

  /// Strona, która robi więcej serii.
  Side get busier => left > right ? Side.left : Side.right;

  /// Liczba serii strony [busier], czyli tyle, ile serii ma ćwiczenie.
  int get most => math.max(left, right);

  /// Serie, które robi się na obie strony.
  int get shared => math.min(left, right);

  /// Wszystkie serie obu stron.
  int get total => left + right;

  /// Obie liczby po zmianie [change]; `null`, gdy się zrównały.
  SideSets? map(int Function(int sets) change) =>
      orNull(left: change(left), right: change(right));

  @override
  bool operator ==(Object other) =>
      other is SideSets && other.left == left && other.right == right;

  @override
  int get hashCode => Object.hash(left, right);

  /// Np. „P: 3, L: 2”, od strony z większą liczbą serii.
  @override
  String toString() => [
    for (final side in [busier, busier.other]) '${side.letter}: ${of(side)}',
  ].join(', ');
}
