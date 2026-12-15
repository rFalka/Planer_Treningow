import 'errors.dart';

/// Tempo ćwiczenia zapisane czterema znakami, np. „20x1”.
///
/// Kolejne znaki to czas w sekundach: opuszczania, pauzy na dole, podnoszenia
/// i pauzy na górze. „x” oznacza fazę wykonaną tak szybko, jak się da.
class Tempo {
  Tempo._(this._phases);

  factory Tempo.parse(String text) {
    final normalized = text.trim().toLowerCase();
    if (!_pattern.hasMatch(normalized)) {
      throw ValidationException(
        'Tempo „$text” powinno mieć 4 znaki: cyfry lub x, np. 20x1.',
      );
    }
    return Tempo._([for (final sign in normalized.split('')) _phase(sign)]);
  }

  static final _pattern = RegExp(r'^[0-9x]{4}$');

  static int? _phase(String sign) => sign == 'x' ? null : int.parse(sign);

  /// Czas każdej z czterech faz; `null` oznacza „x”.
  final List<int?> _phases;

  /// Rozwinięcie zapisu dla osoby, która nie zna tej notacji.
  String get description {
    final [eccentric, bottomPause, concentric, topPause] = _phases;
    return [
      'Faza ekscentryczna: ${_movement(eccentric)}',
      'Pauza po niej: ${_pause(bottomPause)}',
      'Faza koncentryczna: ${_movement(concentric)}',
      'Pauza po niej: ${_pause(topPause)}',
    ].join('\n');
  }

  static String _movement(int? seconds) =>
      seconds == null ? 'najszybciej, jak się da' : '$seconds s';

  static String _pause(int? seconds) => switch (seconds) {
    null => 'jak najkrótsza',
    0 => 'brak',
    _ => '$seconds s',
  };

  @override
  bool operator ==(Object other) =>
      other is Tempo && other.toString() == toString();

  @override
  int get hashCode => toString().hashCode;

  @override
  String toString() => _phases.map((phase) => phase ?? 'x').join();
}
