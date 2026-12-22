import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/errors.dart';
import '../../domain/exercise.dart';
import '../../domain/language.dart';
import '../../domain/strength_test.dart';
import '../formatting.dart';
import '../theme.dart';
import '../widgets/circle_button.dart';
import '../widgets/segmented_pills.dart';
import '../widgets/tile_description.dart';

/// Dzień testu w kreatorze: data, taper i ćwiczenia z rodzajem testu.
/// Zwraca nowy [TestDay] albo `null` po zamknięciu bez zapisu.
class TestDayFormScreen extends StatefulWidget {
  const TestDayFormScreen({super.key, required this.exercises, this.initial});

  /// Ćwiczenia siłowe planu do wyboru, każde raz.
  final List<StrengthExercise> exercises;

  /// Test do zmiany; `null` przy nowym.
  final TestDay? initial;

  static Future<TestDay?> open(
    BuildContext context, {
    required List<StrengthExercise> exercises,
    TestDay? initial,
  }) => Navigator.of(context).push(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => TestDayFormScreen(exercises: exercises, initial: initial),
    ),
  );

  @override
  State<TestDayFormScreen> createState() => _TestDayFormScreenState();
}

/// Wybór jednego ćwiczenia w formularzu.
class _Choice {
  _Choice(this.exercise, TestedExercise? initial)
    : isOn = initial != null,
      kind = initial?.kind ?? TestKind.oneRepMax,
      reps = TextEditingController(
        text: initial?.kind == TestKind.repMax ? '${initial!.reps}' : '3',
      ),
      load = TextEditingController(text: initial?.load?.text ?? '');

  final StrengthExercise exercise;
  bool isOn;
  TestKind kind;
  final TextEditingController reps;
  final TextEditingController load;

  /// Rodzaje testu dostępne dla ćwiczenia: maks. powtórzeń tylko z masą
  /// ciała.
  List<TestKind> get kinds => [
    for (final kind in TestKind.values)
      if (kind != TestKind.maxReps || exercise.usesBodyweight) kind,
  ];

  TestedExercise build() => TestedExercise(
    name: exercise.name,
    kind: kind,
    reps: kind == TestKind.repMax
        ? int.tryParse(reps.text.trim()) ??
              (throw ValidationException(
                tr(
                  '${exercise.name}: wpisz liczbę powtórzeń testu.',
                  '${exercise.name}: enter the number of reps for the test.',
                ),
              ))
        : 1,
    load: kind == TestKind.amrap ? TestLoad.parse(load.text) : null,
  );

  void dispose() {
    reps.dispose();
    load.dispose();
  }
}

class _TestDayFormScreenState extends State<TestDayFormScreen> {
  late DateTime _date =
      widget.initial?.date ?? _day(clock.now().add(const Duration(days: 28)));
  late TaperMode _taper = widget.initial?.taper ?? TaperMode.days7;
  late final List<_Choice> _choices = [
    for (final exercise in widget.exercises)
      _Choice(exercise, widget.initial?.exerciseNamed(exercise.name)),
  ];
  String? _error;

  static DateTime _day(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  @override
  void dispose() {
    for (final choice in _choices) {
      choice.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = _day(clock.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(today) ? today : _date,
      firstDate: today,
      lastDate: DateTime(today.year + 2, today.month, today.day),
      helpText: tr('Dzień testu', 'Test day'),
    );
    if (picked != null) setState(() => _date = _day(picked));
  }

  void _save() {
    try {
      final test = TestDay(
        date: _date,
        taper: _taper,
        exercises: [
          for (final choice in _choices)
            if (choice.isOn) choice.build(),
        ],
      );
      Navigator.of(context).pop(test);
    } on ValidationException catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        leadingWidth: screenPadding + 44,
        leading: Padding(
          padding: const EdgeInsets.only(left: screenPadding),
          child: Center(
            child: CircleButton(
              icon: Icons.close_rounded,
              tooltip: tr('Zamknij bez zapisu', 'Close without saving'),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ),
        title: Text(
          widget.initial == null
              ? tr('Nowy test', 'New test')
              : tr('Test', 'Test'),
        ),
        actions: const [SizedBox(width: screenPadding + 44)],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.only(left: 18, right: 12),
              title: Text(tr('Dzień testu', 'Test day')),
              subtitle: TileDescription(formatShortDate(_date)),
              trailing: const Icon(Icons.calendar_month_outlined),
              onTap: _pickDate,
            ),
          ),
          const SizedBox(height: 16),
          Text('Taper', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedPills(
            labels: [for (final mode in TaperMode.values) mode.label],
            selected: _taper.index,
            onSelected: (index) =>
                setState(() => _taper = TaperMode.values[index]),
          ),
          const SizedBox(height: 6),
          Text(switch (_taper) {
            TaperMode.own => tr(
              'Aplikacja nie zmienia treningów; taper jest w planie.',
              'The app does not change the workouts; the taper is in the '
                  'plan.',
            ),
            _ => tr(
              'Przez ${_taper.days} dni przed testem: serie mniej więcej '
                  'o połowę, te same powtórzenia i RIR, bez izolacji; '
                  'ostatnie ${TestDay.finalDays} dni najlepiej wolne.',
              'For ${_taper.days} days before the test: about half the '
                  'sets, same reps and RIR, no isolation; ideally rest for '
                  'the last ${TestDay.finalDays} days.',
            ),
          }, style: muted),
          const SizedBox(height: 16),
          Text(
            tr('Ćwiczenia', 'Exercises'),
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (_choices.isEmpty)
            Text(
              tr(
                'Najpierw dodaj do planu ćwiczenia z ciężarem.',
                'First add exercises with weight to the plan.',
              ),
              style: muted,
            ),
          for (final choice in _choices) _choiceCard(choice),
          if (_error case final error?)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                error,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(screenPadding),
        child: FilledButton(
          onPressed: _save,
          style: FilledButton.styleFrom(minimumSize: const Size(64, 58)),
          child: Text(tr('Zapisz', 'Save')),
        ),
      ),
    );
  }

  Widget _choiceCard(_Choice choice) {
    final kinds = choice.kinds;
    if (!kinds.contains(choice.kind)) choice.kind = TestKind.oneRepMax;
    return Card(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CheckboxListTile(
              contentPadding: const EdgeInsets.only(left: 18, right: 12),
              title: Text(choice.exercise.name),
              value: choice.isOn,
              onChanged: (value) =>
                  setState(() => choice.isOn = value ?? false),
            ),
            if (choice.isOn)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    SegmentedPills(
                      labels: [for (final kind in kinds) _short(kind)],
                      selected: kinds.indexOf(choice.kind),
                      onSelected: (index) =>
                          setState(() => choice.kind = kinds[index]),
                    ),
                    if (choice.kind == TestKind.repMax)
                      TextField(
                        controller: choice.reps,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: tr('Powtórzenia (2–12)', 'Reps (2–12)'),
                        ),
                      ),
                    if (choice.kind == TestKind.amrap)
                      TextField(
                        controller: choice.load,
                        keyboardType: TextInputType.text,
                        decoration: InputDecoration(
                          labelText: choice.exercise.usesBodyweight
                              ? tr(
                                  'Obciążenie (np. 10 kg albo 75%)',
                                  'Added weight (e.g. 10 kg or 75%)',
                                )
                              : tr(
                                  'Ciężar (np. 80 kg albo 75%)',
                                  'Weight (e.g. 80 kg or 75%)',
                                ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _short(TestKind kind) => switch (kind) {
    TestKind.oneRepMax => '1RM',
    TestKind.repMax => 'xRM',
    TestKind.maxReps => tr('Maks.', 'Max reps'),
    TestKind.amrap => 'AMRAP',
  };
}
