import 'errors.dart';
import 'exercise.dart';
import 'formatting.dart';
import 'language.dart';
import 'weekday.dart';

/// Rodzaj testu jednego ćwiczenia.
enum TestKind {
  oneRepMax('1RM', '1RM'),
  repMax('Kilka powtórzeń (xRM)', 'A few reps (xRM)'),
  maxReps('Maks. powtórzeń', 'Max reps'),
  amrap('AMRAP na ciężarze', 'AMRAP at a weight');

  const TestKind(this._polish, this._english);

  final String _polish;
  final String _english;

  String get label => tr(_polish, _english);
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
      throw ValidationException(
        tr(
          'Ciężar AMRAP: wpisz np. 80 kg albo 75%.',
          'AMRAP weight: enter e.g. 80 kg or 75%.',
        ),
      );
    }
    if (isPercent) {
      if (number > 100) {
        throw ValidationException(
          tr(
            'Ciężar AMRAP: procent szacunku 1RM nie może przekraczać 100.',
            'AMRAP weight: the percentage of estimated 1RM cannot '
                'exceed 100.',
          ),
        );
      }
      return TestLoad.percent(number);
    }
    if (number > 1000) {
      throw ValidationException(
        tr(
          'Ciężar AMRAP: podaj do 1000 kg.',
          'AMRAP weight: enter up to 1000 kg.',
        ),
      );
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
      throw ValidationException(
        tr('Test: wybierz ćwiczenie.', 'Test: choose an exercise.'),
      );
    }
    if (kind == TestKind.repMax && (reps < minRepMax || reps > maxRepMax)) {
      throw ValidationException(
        tr(
          '$name: test xRM ma od $minRepMax do $maxRepMax powtórzeń.',
          '$name: an xRM test has $minRepMax to $maxRepMax reps.',
        ),
      );
    }
    if (kind == TestKind.amrap && load == null) {
      throw ValidationException(
        tr(
          '$name: podaj ciężar testu AMRAP.',
          '$name: enter the weight for the AMRAP test.',
        ),
      );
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
    TestKind.maxReps => tr('maks. powtórzeń', 'max reps'),
    TestKind.amrap => 'AMRAP ${load!.label}',
  };
}

/// Jak przygotować się do testu: taper wbudowany w aplikację albo własny
/// w planie trenera.
enum TaperMode {
  days7('7 dni', '7 days', 7),
  days14('14 dni', '14 days', 14),
  own('Własny', 'Own', 0);

  const TaperMode(this._polish, this._english, this.days);

  final String _polish;
  final String _english;

  String get label => tr(_polish, _english);

  /// Długość taperu razem z ostatnimi dniami odpoczynku; 0 przy własnym.
  final int days;
}

/// Faza przygotowania do testu w danym dniu.
enum TaperPhase {
  /// Taper: mniej serii, te same powtórzenia i RIR, bez izolacji.
  taper('Taper', 'Taper'),

  /// Ostatnie dni przed testem: najlepiej odpoczynek, a trening bardzo lekki.
  finalDays('Lekko przed testem', 'Light before the test'),

  /// Dzień testu.
  testDay('Dzień testu', 'Test day');

  const TaperPhase(this._polish, this._english);

  final String _polish;
  final String _english;

  String get label => tr(_polish, _english);
}

/// Test w planie: ćwiczenia z rodzajem testu i taper, bez terminu. Termin
/// podają klasy pochodne: data albo dzień w tygodniu planu.
sealed class PlannedTest {
  PlannedTest({required this.taper, required List<TestedExercise> exercises})
    : exercises = List.unmodifiable(exercises) {
    if (exercises.isEmpty) {
      throw ValidationException(
        tr(
          'Test: wybierz co najmniej jedno ćwiczenie.',
          'Test: choose at least one exercise.',
        ),
      );
    }
    final names = <String>{};
    for (final exercise in exercises) {
      if (!names.add(exerciseKey(exercise.name))) {
        throw ValidationException(
          tr(
            'Test: ćwiczenie „${exercise.name}” jest dwa razy.',
            'Test: the exercise “${exercise.name}” appears twice.',
          ),
        );
      }
    }
  }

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
  PlannedTest withRenamed(String from, String to);

  /// Ćwiczenia po zmianie nazwy z [from] na [to]. Gdy [to] już jest
  /// w teście, zostaje jedno.
  List<TestedExercise> _renamed(String from, String to) {
    final renamed = exerciseNamed(from);
    if (renamed == null) return exercises;
    final isTaken =
        exerciseKey(from) != exerciseKey(to) && exerciseNamed(to) != null;
    return [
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
    ];
  }
}

/// Test w tygodniu planu, np. „tydzień 2 bloku, piątek”. Przesuwa się razem
/// z planem, a datę dostaje, gdy ćwiczący wybierze początek planu.
class BlockTest extends PlannedTest {
  BlockTest({
    required this.week,
    required this.day,
    super.taper = TaperMode.days7,
    required super.exercises,
  }) {
    if (week < 1) {
      throw ValidationException(
        tr(
          'Test: tydzień bloku liczy się od 1.',
          'Test: block weeks start at 1.',
        ),
      );
    }
  }

  /// Tydzień bloku, od 1.
  final int week;
  final Weekday day;

  /// Ten test z datą [date].
  TestDay on(DateTime date) =>
      TestDay(date: date, taper: taper, exercises: exercises);

  @override
  BlockTest withRenamed(String from, String to) => BlockTest(
    week: week,
    day: day,
    taper: taper,
    exercises: _renamed(from, to),
  );
}

/// Dzień testu z datą, np. zawody: data, ćwiczenia z rodzajem testu i taper.
class TestDay extends PlannedTest {
  TestDay({
    required DateTime date,
    super.taper = TaperMode.days7,
    required super.exercises,
  }) : date = DateTime(date.year, date.month, date.day);

  /// Ostatnie dni przed testem, w które najlepiej odpocząć.
  static const finalDays = 2;

  /// Sam dzień, bez godziny.
  final DateTime date;

  @override
  TestDay withRenamed(String from, String to) =>
      copyWith(exercises: _renamed(from, to));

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
