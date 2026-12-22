import 'errors.dart';
import 'exercise.dart';
import 'formatting.dart';

/// Rodzaj testu jednego ćwiczenia.
enum TestKind {
  oneRepMax('1RM'),
  repMax('Kilka powtórzeń (xRM)'),
  maxReps('Maks. powtórzeń'),
  amrap('AMRAP na ciężarze');

  const TestKind(this.label);

  final String label;
}

/// Ciężar w teście AMRAP: w kilogramach (w ćwiczeniu z masą ciała samo
/// obciążenie) albo w procentach szacunku 1RM.
class TestLoad {
  const TestLoad.kilograms(double this.kilograms) : percent = null;
  const TestLoad.percent(double this.percent) : kilograms = null;

  final double? kilograms;
  final double? percent;

  /// Odczytuje „80”, „80 kg”, „82,5 kg” albo „75%”.
  static TestLoad parse(String text) {
    final trimmed = text.trim().toLowerCase().replaceAll(' ', '');
    final isPercent = trimmed.endsWith('%');
    final number = double.tryParse(
      trimmed.replaceAll('%', '').replaceAll('kg', '').replaceAll(',', '.'),
    );
    if (number == null || number <= 0) {
      throw const ValidationException(
        'Ciężar AMRAP: wpisz np. 80 kg albo 75%.',
      );
    }
    if (isPercent) {
      if (number > 100) {
        throw const ValidationException(
          'Ciężar AMRAP: procent szacunku 1RM nie może przekraczać 100.',
        );
      }
      return TestLoad.percent(number);
    }
    if (number > 1000) {
      throw const ValidationException('Ciężar AMRAP: podaj do 1000 kg.');
    }
    return TestLoad.kilograms(number);
  }

  /// Ciężar podniesiony w teście przy szacunku [oneRepMaxKg] i masie ciała
  /// [bodyKg] (0 w ćwiczeniu bez masy ciała).
  double totalKg({required double oneRepMaxKg, double bodyKg = 0}) =>
      switch ((kilograms, percent)) {
        (final kg?, _) => kg + bodyKg,
        (_, final percent?) => oneRepMaxKg * percent / 100,
        _ => 0,
      };

  /// Np. „80 kg” albo „75% 1RM”.
  String get label => switch ((kilograms, percent)) {
    (final kg?, _) => '${formatWeight(kg)} kg',
    (_, final percent?) => '${formatWeight(percent)}% 1RM',
    _ => '',
  };

  /// Zapis w polu kreatora, np. „80” albo „75%”.
  String get text => switch ((kilograms, percent)) {
    (final kg?, _) => formatWeight(kg),
    (_, final percent?) => '${formatWeight(percent)}%',
    _ => '',
  };

  @override
  bool operator ==(Object other) =>
      other is TestLoad &&
      other.kilograms == kilograms &&
      other.percent == percent;

  @override
  int get hashCode => Object.hash(kilograms, percent);
}

/// Ćwiczenie sprawdzane w dniu testu.
class TestedExercise {
  TestedExercise({
    required this.name,
    required this.kind,
    int reps = 1,
    this.load,
  }) : reps = kind == TestKind.repMax ? reps : 1 {
    if (name.trim().isEmpty) {
      throw const ValidationException('Test: wybierz ćwiczenie.');
    }
    if (kind == TestKind.repMax && (reps < minRepMax || reps > maxRepMax)) {
      throw ValidationException(
        '$name: test xRM ma od $minRepMax do $maxRepMax powtórzeń.',
      );
    }
    if (kind == TestKind.amrap && load == null) {
      throw ValidationException('$name: podaj ciężar testu AMRAP.');
    }
  }

  static const minRepMax = 2;
  static const maxRepMax = 12;

  /// Nazwa ćwiczenia z planu.
  final String name;
  final TestKind kind;

  /// Powtórzenia w teście xRM, np. 3 dla 3RM; w 1RM 1.
  final int reps;

  /// Ciężar w teście AMRAP.
  final TestLoad? load;

  /// Czy test to podejścia z rosnącym ciężarem (1RM, xRM), a nie jedna
  /// seria do upadku.
  bool get hasAttempts => kind == TestKind.oneRepMax || kind == TestKind.repMax;

  /// Np. „1RM”, „3RM”, „maks. powtórzeń”, „AMRAP 80 kg”.
  String get label => switch (kind) {
    TestKind.oneRepMax => '1RM',
    TestKind.repMax => '${reps}RM',
    TestKind.maxReps => 'maks. powtórzeń',
    TestKind.amrap => 'AMRAP ${load!.label}',
  };
}

/// Jak przygotować się do testu: taper wbudowany w aplikację albo własny
/// w planie trenera.
enum TaperMode {
  days7('7 dni', 7),
  days14('14 dni', 14),
  own('Własny', 0);

  const TaperMode(this.label, this.days);

  final String label;

  /// Długość taperu razem z ostatnimi dniami odpoczynku; 0 przy własnym.
  final int days;
}

/// Faza przygotowania do testu w danym dniu.
enum TaperPhase {
  /// Taper: mniej serii, te same powtórzenia i RIR, bez izolacji.
  taper('Taper'),

  /// Ostatnie dni przed testem: najlepiej odpoczynek, a trening bardzo lekki.
  finalDays('Lekko przed testem'),

  /// Dzień testu.
  testDay('Dzień testu');

  const TaperPhase(this.label);

  final String label;
}

/// Dzień testu w planie: data, ćwiczenia z rodzajem testu i taper.
class TestDay {
  TestDay({
    required DateTime date,
    this.taper = TaperMode.days7,
    required List<TestedExercise> exercises,
  }) : date = DateTime(date.year, date.month, date.day),
       exercises = List.unmodifiable(exercises) {
    if (exercises.isEmpty) {
      throw const ValidationException(
        'Test: wybierz co najmniej jedno ćwiczenie.',
      );
    }
    final names = <String>{};
    for (final exercise in exercises) {
      if (!names.add(exerciseKey(exercise.name))) {
        throw ValidationException(
          'Test: ćwiczenie „${exercise.name}” jest dwa razy.',
        );
      }
    }
  }

  /// Ostatnie dni przed testem, w które najlepiej odpocząć.
  static const finalDays = 2;

  /// Sam dzień, bez godziny.
  final DateTime date;
  final TaperMode taper;
  final List<TestedExercise> exercises;

  /// Ćwiczenie o nazwie [name]; `null`, gdy go nie ma w teście.
  TestedExercise? exerciseNamed(String name) {
    final key = exerciseKey(name);
    for (final exercise in exercises) {
      if (exerciseKey(exercise.name) == key) return exercise;
    }
    return null;
  }

  /// Ten sam test po zmianie nazwy ćwiczenia w planie z [from] na [to].
  /// Gdy [to] już jest w teście, zostaje jedno.
  TestDay withRenamed(String from, String to) {
    final renamed = exerciseNamed(from);
    if (renamed == null) return this;
    final isTaken =
        exerciseKey(from) != exerciseKey(to) && exerciseNamed(to) != null;
    return copyWith(
      exercises: [
        for (final exercise in exercises)
          if (exercise != renamed)
            exercise
          else if (!isTaken)
            TestedExercise(
              name: to,
              kind: exercise.kind,
              reps: exercise.reps,
              load: exercise.load,
            ),
      ],
    );
  }

  /// Dni kalendarzowe od [now] do testu; ujemne po teście.
  int daysUntil(DateTime now) => DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;

  /// Faza w dniu [now]; `null` przed taperem, po teście i przy własnym
  /// taperze trenera (wtedy liczy się tylko dzień testu).
  TaperPhase? phaseAt(DateTime now) {
    final days = daysUntil(now);
    if (days < 0) return null;
    if (days == 0) return TaperPhase.testDay;
    if (taper == TaperMode.own) return null;
    if (days <= finalDays) return TaperPhase.finalDays;
    if (days <= taper.days) return TaperPhase.taper;
    return null;
  }

  /// Pierwszy dzień taperu; `null` przy własnym taperze.
  DateTime? get taperStart => taper == TaperMode.own
      ? null
      : DateTime(date.year, date.month, date.day - taper.days);

  TestDay copyWith({
    DateTime? date,
    TaperMode? taper,
    List<TestedExercise>? exercises,
  }) => TestDay(
    date: date ?? this.date,
    taper: taper ?? this.taper,
    exercises: exercises ?? this.exercises,
  );
}

/// Najbliższy test z [tests], który jeszcze się nie odbył; `null`, gdy
/// takiego nie ma.
TestDay? nextTest(Iterable<TestDay> tests, DateTime now) {
  TestDay? best;
  for (final test in tests) {
    if (test.daysUntil(now) < 0) continue;
    if (best == null || test.date.isBefore(best.date)) best = test;
  }
  return best;
}
