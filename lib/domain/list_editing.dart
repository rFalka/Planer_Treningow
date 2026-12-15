/// Zmiany listy, które zwracają nową listę, zamiast zmieniać istniejącą.
///
/// Plany i treningi są niezmienne, więc kreator po każdej zmianie tworzy nowy
/// plan. Dzięki temu cofnięcie usunięcia to zwykły powrót do poprzedniego.
extension ListEditing<T> on List<T> {
  List<T> withAdded(T item) => [...this, item];

  List<T> withInserted(int index, T item) => [...this]..insert(index, item);

  List<T> withReplaced(int index, T item) => [...this]..[index] = item;

  List<T> without(int index) => [...this]..removeAt(index);

  /// Przenosi element tak, żeby w nowej liście stał pod indeksem [to].
  List<T> withMoved(int from, int to) {
    final items = [...this];
    items.insert(to, items.removeAt(from));
    return items;
  }
}
