import '../domain/endurance_equipment.dart';
import '../domain/endurance_protocol.dart';
import '../domain/endurance_result.dart';
import '../domain/errors.dart';
import '../domain/exercise.dart';
import '../domain/language.dart';
import '../domain/protocol_notation.dart';
import '../domain/protocol_run.dart';
import '../domain/stair_machine.dart';
import '../domain/week_change.dart';
import 'json_fields.dart';

// Protokół zapisuje się w tej samej notacji, w której wpisuje go trener,
// zawsze po angielsku, żeby zapis nie zależał od języka aplikacji.

String partsToText(List<ProtocolPart> parts, {bool isMain = false}) =>
    formatParts(parts, language: Language.english, isMain: isMain);

/// Pola właściwe dla treningu wytrzymałościowego, bez wspólnych.
Map<String, Object?> enduranceToJson(EnduranceExercise exercise) => {
  'type': 'endurance',
  'equipment': exercise.equipment.name,
  if (exercise.equipmentName.isNotEmpty)
    'equipmentName': exercise.equipmentName,
  'incline': ?exercise.incline,
  ...protocolToJson(exercise.protocol),
};

Map<String, Object?> protocolToJson(EnduranceProtocol protocol) => {
  if (protocol.warmUp.isNotEmpty) 'warmUp': partsToText(protocol.warmUp),
  'main': partsToText(protocol.main, isMain: true),
  if (protocol.coolDown.isNotEmpty) 'coolDown': partsToText(protocol.coolDown),
};

EnduranceProtocol protocolFrom(JsonFields fields) => parseProtocol(
  fields.text('main'),
  warmUp: fields.optionalText('warmUp') ?? '',
  coolDown: fields.optionalText('coolDown') ?? '',
);

EnduranceExercise enduranceFromFields(
  JsonFields fields, {
  required String name,
  required List<String> notes,
  required List<WeekChange> changes,
}) {
  final equipment = fields.text('equipment');
  // Sprzęt z nowszej wersji aplikacji zostaje pod swoją nazwą.
  final known = EnduranceEquipment.values.asNameMap()[equipment];
  return EnduranceExercise(
    name: name,
    equipment: known ?? EnduranceEquipment.other,
    equipmentName:
        fields.optionalText('equipmentName') ??
        (known == null ? equipment : ''),
    incline: fields.optionalDecimal('incline'),
    protocol: protocolFrom(fields),
    notes: notes,
    changes: changes,
  );
}

Map<String, Object?> enduranceResultToJson(EnduranceResult result) => {
  'startedAt': result.startedAt.toUtc().toIso8601String(),
  'laps': _lapsToJson(result.laps),
  'metric': ?result.metric?.name,
  'output': ?result.output,
  'incline': ?result.incline,
  'steps': ?result.stepsPerMinute,
  'machine': ?result.machine?.name,
  'rpe': ?result.effort,
};

EnduranceResult enduranceResultFrom(JsonFields fields) {
  final metric = EnduranceMetric.values
      .asNameMap()[fields.optionalText('metric')];
  return EnduranceResult(
    startedAt: fields.dateTime('startedAt'),
    laps: _lapsFrom(fields),
    metric: metric,
    // Wartość w nieznanej jednostce nic by nie znaczyła.
    output: metric == null ? null : fields.optionalDecimal('output'),
    incline: fields.optionalDecimal('incline'),
    stepsPerMinute: fields.optionalNumber('steps'),
    machine: StairMachine.values.asNameMap()[fields.optionalText('machine')],
    effort: fields.optionalNumber('rpe'),
  );
}

/// Odcinki jako trójki liczb: numer, początek i czas w sekundach. Osobne
/// obiekty wydłużyłyby kod z wynikami.
List<int> _lapsToJson(List<Lap> laps) => [
  for (final lap in laps) ...[
    lap.step,
    lap.start.inSeconds,
    lap.duration.inSeconds,
  ],
];

List<Lap> _lapsFrom(JsonFields fields) {
  final numbers = fields.list<int>('laps');
  if (numbers.length % 3 != 0 || numbers.any((number) => number < 0)) {
    throw StorageException(
      tr(
        'Zapis odcinków jest uszkodzony.',
        'The record of intervals is damaged.',
      ),
    );
  }
  return [
    for (var index = 0; index < numbers.length; index += 3)
      (
        step: numbers[index],
        start: Duration(seconds: numbers[index + 1]),
        duration: Duration(seconds: numbers[index + 2]),
      ),
  ];
}

/// Trwający protokół, żeby po zamknięciu aplikacji ruszył z tego samego
/// miejsca.
Map<String, Object?> protocolRunToJson(ProtocolRun run) => {
  'startedAt': run.startedAt.toUtc().toIso8601String(),
  'laps': _lapsToJson(run.laps),
  if (!run.isFinished) ...{
    'index': run.index,
    'stepStartedAt': run.stepStartedAt.toUtc().toIso8601String(),
    if (run.paused > Duration.zero) 'pausedMs': run.paused.inMilliseconds,
    'pausedAt': ?run.pausedAt?.toUtc().toIso8601String(),
  },
};

ProtocolRun protocolRunFrom(JsonFields fields, EnduranceExercise exercise) =>
    ProtocolRun.restored(
      exercise.protocol.steps,
      startedAt: fields.dateTime('startedAt'),
      laps: _lapsFrom(fields),
      index: fields.optionalNumber('index'),
      stepStartedAt: fields.has('stepStartedAt')
          ? fields.dateTime('stepStartedAt')
          : null,
      paused: Duration(milliseconds: fields.optionalNumber('pausedMs') ?? 0),
      pausedAt: fields.has('pausedAt') ? fields.dateTime('pausedAt') : null,
    );
