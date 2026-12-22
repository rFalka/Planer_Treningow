import 'errors.dart';
import 'language.dart';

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
        tr(
          'Tempo „$text” powinno mieć 4 znaki: cyfry lub x, np. 20x1.',
          'Tempo “$text” should have 4 characters: digits or x, e.g. '
              '20x1.',
        ),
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
      tr(
        'Faza ekscentryczna: ${_movement(eccentric)}',
        'Eccentric phase: ${_movement(eccentric)}',
      ),
      tr(
        'Pauza po niej: ${_pause(bottomPause)}',
        'Pause after it: ${_pause(bottomPause)}',
      ),
      tr(
        'Faza koncentryczna: ${_movement(concentric)}',
        'Concentric phase: ${_movement(concentric)}',
      ),
      tr(
        'Pauza po niej: ${_pause(topPause)}',
        'Pause after it: ${_pause(topPause)}',
      ),
    ].join('\n');
  }

  static String _movement(int? seconds) => seconds == null
      ? tr('najszybciej, jak się da', 'as fast as possible')
      : '$seconds s';

  static String _pause(int? seconds) => switch (seconds) {
    null => tr('jak najkrótsza', 'as short as possible'),
    0 => tr('brak', 'none'),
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
