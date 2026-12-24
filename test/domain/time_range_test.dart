import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/time_range.dart';

import '../recordings.dart';

void main() {
  // 1, 2 i 4 min.
  final ranges = pyramidWork;
  double seconds(TimeRange range) => range.length.inSeconds.toDouble();

  test('średni czas odcinka to suma przez liczbę odcinków', () {
    expect(ranges.meanOf(seconds), 140);
  });

  test('w średniej mocy dłuższy odcinek waży więcej', () {
    double powerIn(TimeRange range) => range.length.inMinutes < 4 ? 300 : 200;
    // 3 min po 300 W i 4 min po 200 W.
    expect(ranges.meanByTimeOf(powerIn), closeTo(1700 / 7, 1e-9));
    expect(ranges.meanOf(powerIn), closeTo(800 / 3, 1e-9));
  });

  test('odcinek bez pomiaru się nie liczy', () {
    double? value(TimeRange range) => range == ranges.last ? null : 10;
    expect(ranges.meanOf(value), 10);
    expect(ranges.meanByTimeOf(value), 10);
    expect(ranges.meanOf((_) => null), isNull);
    expect(const <TimeRange>[].meanByTimeOf(seconds), isNull);
  });
}
