import 'training_break.dart';
import 'weekday.dart';

/// Tydzień treningowy, od poniedziałku do niedzieli według czasu telefonu.
class TrainingWeek implements Comparable<TrainingWeek> {
  TrainingWeek.of(DateTime date)
    : monday = DateTime(date.year, date.month, date.day - (date.weekday - 1));

  /// Początek tygodnia: poniedziałek o północy.
  final DateTime monday;

  DateTime get sunday => dateOf(Weekday.sunday);

  TrainingWeek get previous => TrainingWeek.of(_day(-7));
  TrainingWeek get next => TrainingWeek.of(_day(7));

  /// Data dnia [day] w tym tygodniu.
  DateTime dateOf(Weekday day) => _day(day.index);

  // Dni liczy kalendarz, a nie 24 godziny, bo przy zmianie czasu doba ma 23
  // albo 25 godzin.
  DateTime _day(int offset) =>
      DateTime(monday.year, monday.month, monday.day + offset);

  bool contains(DateTime date) => TrainingWeek.of(date) == this;

  bool isBefore(TrainingWeek other) => compareTo(other) < 0;
  bool isAfter(TrainingWeek other) => compareTo(other) > 0;

  @override
  int compareTo(TrainingWeek other) => calendarDays(other.monday, monday);

  @override
  bool operator ==(Object other) =>
      other is TrainingWeek && other.monday == monday;

  @override
  int get hashCode => monday.hashCode;
}
