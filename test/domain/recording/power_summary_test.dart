import 'package:flutter_test/flutter_test.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/power_summary.dart';
import 'package:planer_treningow/domain/recording/recording.dart';

PowerSummary? _summary(List<(int seconds, double watts)> parts) =>
    PowerSummary.of(
      Recording(
        activity: Activity.cycling,
        start: DateTime.utc(2026, 12, 21, 17),
        channels: {
          Channel.power: [
            for (final (seconds, watts) in parts)
              for (var second = 0; second < seconds; second++) watts,
          ],
        },
      ),
    );

void main() {
  test('równa jazda ma moc znormalizowaną równą średniej', () {
    final steady = _summary(const [(1200, 200)])!;
    expect(steady.average, 200);
    expect(steady.normalized, closeTo(200, 0.001));
    expect(steady.variability, closeTo(1, 0.001));
    expect(steady.kilojoules, closeTo(240, 0.001));
  });

  test('zmienna męczy bardziej, niż wynika ze średniej', () {
    final varied = _summary(const [(600, 300), (600, 100)])!;
    expect(varied.average, 200);
    // Czwarty pierwiastek ze średniej 300⁴ i 100⁴.
    expect(varied.normalized, closeTo(253, 1));
    expect(varied.variability, closeTo(1.27, 0.01));
  });

  test('krótkie zrywy wygładza średnia z 30 s', () {
    final sprints = _summary([
      for (var index = 0; index < 60; index++) ...const [(10, 400), (10, 0)],
    ])!;
    expect(sprints.average, 200);
    expect(sprints.normalized, closeTo(200, 25));
  });

  test('pauzy się nie liczą, a zera tak', () {
    final paused = _summary(const [(600, 200), (300, double.nan), (600, 200)])!;
    expect(paused.average, 200);
    expect(paused.kilojoules, closeTo(240, 0.001));
    expect(_summary(const [(600, 200), (600, 0)])!.average, 100);
  });

  test('z kilku minut nie ma mocy znormalizowanej', () {
    final short = _summary(const [(300, 250)])!;
    expect(short.average, 250);
    expect(short.normalized, isNull);
    expect(short.variability, isNull);
  });

  test('bez pomiaru mocy nie ma podsumowania', () {
    expect(_summary(const [(600, double.nan)]), isNull);
  });
}
