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

/// Średnie z kilku fragmentów; `null`, gdy w żadnym nie ma tej liczby.
extension TimeRanges on Iterable<TimeRange> {
  /// Ile wypada na jeden fragment, np. czasu albo dystansu.
  double? meanOf(double? Function(TimeRange range) valueOf) =>
      _mean(valueOf, (_) => 1);

  /// Średnia, w której dłuższy fragment waży więcej, np. tętna albo mocy.
  double? meanByTimeOf(double? Function(TimeRange range) valueOf) =>
      _mean(valueOf, (range) => range.length.inSeconds);

  double? _mean(
    double? Function(TimeRange range) valueOf,
    int Function(TimeRange range) weightOf,
  ) {
    var sum = 0.0;
    var weight = 0;
    for (final range in this) {
      final value = valueOf(range);
      if (value == null) continue;
      sum += value * weightOf(range);
      weight += weightOf(range);
    }
    return weight == 0 ? null : sum / weight;
  }
}
