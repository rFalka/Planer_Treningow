import 'errors.dart';
import 'formatting.dart';
import 'language.dart';

/// Długość odcinka: czas albo dystans. Odcinek na czas kończy się sam,
/// a na dystans po dotknięciu, bo aplikacja nie mierzy drogi.
class SegmentLength {
  SegmentLength.time(Duration this.duration) : meters = null {
    if (duration! < const Duration(seconds: 1)) {
      throw ValidationException(
        tr(
          'Odcinek musi trwać co najmniej 1 s.',
          'An interval must last at least 1 s.',
        ),
      );
    }
  }

  SegmentLength.distance(int this.meters) : duration = null {
    if (meters! < 1) {
      throw ValidationException(
        tr(
          'Odcinek musi mieć co najmniej 1 m.',
          'An interval must be at least 1 m.',
        ),
      );
    }
  }

  /// `null` w odcinku na dystans.
  final Duration? duration;

  /// `null` w odcinku na czas.
  final int? meters;

  bool get isTimed => duration != null;

  /// Połowa odcinka: czas do 30 s, dystans do 100 m, a krótkie odcinki
  /// dokładniej, bo inaczej 30 s zostałoby bez zmian.
  SegmentLength get half => switch (duration) {
    final duration? => SegmentLength.time(
      Duration(
        seconds: _half(
          duration.inSeconds,
          step: duration < const Duration(minutes: 2) ? 5 : 30,
        ),
      ),
    ),
    null => SegmentLength.distance(
      _half(meters!, step: meters! < 400 ? 10 : 100),
    ),
  };

  static int _half(int value, {required int step}) {
    final rounded = (value / 2 / step).round() * step;
    return rounded > 0 ? rounded : (value + 1) ~/ 2;
  }

  @override
  bool operator ==(Object other) =>
      other is SegmentLength &&
      other.duration == duration &&
      other.meters == meters;

  @override
  int get hashCode => Object.hash(duration, meters);

  @override
  String toString() => switch (duration) {
    final duration? => formatDuration(duration),
    null when meters! % 1000 == 0 => '${meters! ~/ 1000} km',
    null => '$meters m',
  };
}
