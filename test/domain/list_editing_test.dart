import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/list_editing.dart';

void main() {
  const items = ['a', 'b', 'c'];

  test('dodaje, wstawia, zastępuje i usuwa', () {
    expect(items.withAdded('d'), ['a', 'b', 'c', 'd']);
    expect(items.withInserted(1, 'x'), ['a', 'x', 'b', 'c']);
    expect(items.withInserted(3, 'x'), ['a', 'b', 'c', 'x']);
    expect(items.withReplaced(1, 'x'), ['a', 'x', 'c']);
    expect(items.without(0), ['b', 'c']);
  });

  test('przenosi element na wskazane miejsce', () {
    expect(items.withMoved(0, 2), ['b', 'c', 'a']);
    expect(items.withMoved(2, 0), ['c', 'a', 'b']);
    expect(items.withMoved(1, 1), items);
  });

  test('nie zmienia listy, od której zaczyna', () {
    // Lista stała zgłosiłaby błąd przy próbie zmiany.
    items.withMoved(0, 2);
    expect(items, ['a', 'b', 'c']);
  });

  test('odrzuca indeks spoza listy', () {
    expect(() => items.without(3), throwsRangeError);
    expect(() => items.withReplaced(-1, 'x'), throwsRangeError);
  });
}
