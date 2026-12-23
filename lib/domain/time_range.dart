/// Fragment osi czasu, licząc od początku treningu.
typedef TimeRange = ({Duration from, Duration to});

extension TimeRangeLength on TimeRange {
  Duration get length => to - from;
}
