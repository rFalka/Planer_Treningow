/// Fragment osi czasu, licząc od początku treningu.
typedef TimeRange = ({Duration from, Duration to});

extension TimeRangeLength on TimeRange {
  Duration get length => to - from;

  /// Ostatnie 30 s, a w krótszym niż minuta druga połowa. Tętno zdążyło już
  /// dogonić wysiłek.
  TimeRange get ending {
    const usual = Duration(seconds: 30);
    final half = length ~/ 2;
    return (from: to - (half < usual ? half : usual), to: to);
  }
}
