import 'completed_workout.dart';
import 'errors.dart';
import 'heart_rate_zones.dart';
import 'identifier.dart';
import 'language.dart';
import 'result_sharing.dart';
import 'skipped_workout.dart';
import 'training_week.dart';
import 'week_results.dart';

/// Wyniki z jednej wiadomości od podopiecznego: całe tygodnie, od pierwszego
/// niewysłanego.
class ClientReport {
  ClientReport({
    required this.senderId,
    required String name,
    required this.sentAt,
    required Iterable<CompletedWorkout> workouts,
    Iterable<SkippedWorkout> skipped = const [],
    this.heartRateZones,
  }) : name = _cleaned(name),
       workouts = List.unmodifiable(workouts),
       skipped = List.unmodifiable(skipped) {
    if (!isIdentifier(senderId)) {
      throw ValidationException(
        tr(
          'Wyniki mają nieprawidłowy identyfikator nadawcy.',
          'The results have an invalid sender identifier.',
        ),
      );
    }
    if (this.name.isEmpty) {
      throw ValidationException(
        tr('Wyniki muszą mieć podpis.', 'The results must have a signature.'),
      );
    }
    if (this.workouts.isEmpty && this.skipped.isEmpty) {
      throw ValidationException(
        tr('Nie ma wyników do wysłania.', 'There are no results to send.'),
      );
    }
  }

  /// Wyniki z tygodni [weeks] podpisane [name]. Masa ciała i tętno idą tylko
  /// wtedy, gdy pozwala na to [sharing], a strefy [zones] tylko razem
  /// z tętnem.
  factory ClientReport.of(
    Iterable<WeekResults> weeks, {
    required ResultSharing sharing,
    required String name,
    required DateTime sentAt,
    HeartRateZones? zones,
  }) {
    CompletedWorkout allowed(CompletedWorkout workout) {
      final weighed = sharing.includesBodyWeight
          ? workout
          : workout.withoutBodyWeight();
      return sharing.includesHeartRate ? weighed : weighed.withHeartRate(null);
    }

    final workouts = [
      for (final week in weeks)
        for (final workout in week.done) allowed(workout),
    ];
    return ClientReport(
      senderId: sharing.senderId ?? '',
      name: name,
      sentAt: sentAt,
      workouts: workouts,
      skipped: [for (final week in weeks) ...week.skipped],
      heartRateZones: workouts.any((workout) => workout.heartRate != null)
          ? zones
          : null,
    );
  }

  /// Losowy identyfikator aplikacji podopiecznego.
  final String senderId;

  /// Podpis podopiecznego.
  final String name;
  final DateTime sentAt;
  final List<CompletedWorkout> workouts;
  final List<SkippedWorkout> skipped;

  /// Strefy tętna podopiecznego, potrzebne do analizy; `null`, gdy ich nie
  /// podał albo nie wysyła tętna.
  final HeartRateZones? heartRateZones;

  /// Tygodnie z wiadomości, od najnowszego.
  List<WeekResults> get weeks => WeekResults.split(workouts, skipped);

  static String _cleaned(String name) =>
      name.trim().replaceAll(RegExp(r'\s+'), ' ');
}

/// Podopieczny: osoba, której wyniki trener dostaje w wiadomościach.
class Client {
  Client({
    required this.id,
    required this.name,
    required Iterable<String> senderIds,
    required this.lastReportAt,
    required Iterable<CompletedWorkout> workouts,
    Iterable<SkippedWorkout> skipped = const [],
    this.heartRateZones,
    HeartRateZones? sentZones,
  }) : sentZones = sentZones ?? heartRateZones,
       senderIds = Set.unmodifiable(senderIds),
       workouts = List.unmodifiable(
         workouts.toList()..sort((a, b) => b.startedAt.compareTo(a.startedAt)),
       ),
       skipped = List.unmodifiable(skipped) {
    if (!isIdentifier(id)) {
      throw ValidationException(
        tr(
          'Nieprawidłowy identyfikator podopiecznego „$id”.',
          'Invalid client identifier “$id”.',
        ),
      );
    }
    if (name.trim().isEmpty) {
      throw ValidationException(
        tr('Podopieczny musi mieć nazwę.', 'The client must have a name.'),
      );
    }
  }

  /// Nowa osoba z pierwszych wyników.
  factory Client.from(ClientReport report, {required String id}) => Client(
    id: id,
    name: report.name,
    senderIds: {report.senderId},
    lastReportAt: report.sentAt,
    workouts: report.workouts,
    skipped: report.skipped,
    heartRateZones: report.heartRateZones,
  );

  /// Identyfikator w aplikacji trenera, także nazwa pliku.
  final String id;

  /// Nazwa widoczna dla trenera. Na początku podpis podopiecznego, potem
  /// trener może ją zmienić.
  final String name;

  /// Aplikacje, z których przychodziły wyniki. Druga pojawia się, gdy
  /// podopieczny zmieni telefon.
  final Set<String> senderIds;

  /// Kiedy podopieczny wysłał ostatnie wyniki.
  final DateTime lastReportAt;

  /// Treningi, od najnowszego.
  final List<CompletedWorkout> workouts;
  final List<SkippedWorkout> skipped;

  /// Strefy tętna, z których liczy się analiza: przysłane przez
  /// podopiecznego albo poprawione przez trenera.
  final HeartRateZones? heartRateZones;

  /// Strefy z ostatniej wiadomości, która je miała. Dopóki podopieczny ich nie
  /// zmieni, obowiązuje poprawka trenera.
  final HeartRateZones? sentZones;

  /// Tygodnie, od najnowszego.
  List<WeekResults> get weeks => WeekResults.split(workouts, skipped);

  /// Po otrzymaniu [report].
  ///
  /// Dodaje to, czego brakuje, więc ta sama wiadomość wklejona drugi raz nic
  /// nie zmienia. Przy treningu i tygodniu, które są w obu, liczy się nowsza
  /// wiadomość: podopieczny mógł dopisać komentarz albo nadrobić trening.
  Client receive(ClientReport report) {
    final isNewer = !report.sentAt.isBefore(lastReportAt);
    final zones = report.heartRateZones;
    final hasNewZones = isNewer && zones != null && zones != sentZones;
    return Client(
      id: id,
      name: name,
      senderIds: {...senderIds, report.senderId},
      lastReportAt: isNewer ? report.sentAt : lastReportAt,
      workouts: isNewer
          ? _merged(workouts, report.workouts)
          : _merged(report.workouts, workouts),
      skipped: isNewer
          ? _mergedSkips(
              (done: workouts, skipped: skipped),
              (done: report.workouts, skipped: report.skipped),
            )
          : _mergedSkips(
              (done: report.workouts, skipped: report.skipped),
              (done: workouts, skipped: skipped),
            ),
      heartRateZones: hasNewZones ? zones : heartRateZones ?? zones,
      sentZones: hasNewZones ? zones : sentZones ?? zones,
    );
  }

  /// Uzupełniony danymi z [other], np. z kopii zapasowej. To, co już jest,
  /// zostaje bez zmian.
  Client completedWith(Client other) => Client(
    id: id,
    name: name,
    senderIds: {...senderIds, ...other.senderIds},
    lastReportAt: other.lastReportAt.isAfter(lastReportAt)
        ? other.lastReportAt
        : lastReportAt,
    workouts: _merged(other.workouts, workouts),
    skipped: _mergedSkips(
      (done: other.workouts, skipped: other.skipped),
      (done: workouts, skipped: skipped),
    ),
    heartRateZones: heartRateZones ?? other.heartRateZones,
    sentZones: sentZones ?? other.sentZones,
  );

  Client renamed(String name) => _copy(name: name.trim());

  Client withHeartRateZones(HeartRateZones? zones) =>
      _copy(heartRateZones: () => zones);

  Client _copy({String? name, HeartRateZones? Function()? heartRateZones}) =>
      Client(
        id: id,
        name: name ?? this.name,
        senderIds: senderIds,
        lastReportAt: lastReportAt,
        workouts: workouts,
        skipped: skipped,
        heartRateZones: heartRateZones == null
            ? this.heartRateZones
            : heartRateZones(),
        sentZones: sentZones,
      );

  /// Czy oba mają te same wyniki; nazwa i data wysłania się nie liczą.
  bool hasSameResultsAs(Client other) {
    final mine = {for (final workout in workouts) _keyOf(workout): workout};
    return other.workouts.length == workouts.length &&
        other.workouts.every((workout) {
          final own = mine[_keyOf(workout)];
          return own != null &&
              own.comment == workout.comment &&
              own.bodyWeightKg == workout.bodyWeightKg &&
              own.heartRate == workout.heartRate;
        }) &&
        other.skipped.length == skipped.length &&
        other.skipped.every(skipped.contains) &&
        other.heartRateZones == heartRateZones;
  }

  /// Ile treningów z [other] tu brakuje.
  int countNewIn(Iterable<CompletedWorkout> other) {
    final known = workouts.map(_keyOf).toSet();
    return other.where((workout) => !known.contains(_keyOf(workout))).length;
  }

  /// Ten sam trening poznaje się po godzinie rozpoczęcia.
  static int _keyOf(CompletedWorkout workout) =>
      workout.startedAt.millisecondsSinceEpoch;

  /// Nowszy zapis treningu zastępuje starszy, ale bez tętna nie kasuje tego,
  /// które trener już dostał.
  static Iterable<CompletedWorkout> _merged(
    Iterable<CompletedWorkout> older,
    Iterable<CompletedWorkout> newer,
  ) {
    final merged = {for (final workout in older) _keyOf(workout): workout};
    for (final workout in newer) {
      merged.update(
        _keyOf(workout),
        (known) => workout.heartRate == null
            ? workout.withHeartRate(known.heartRate)
            : workout,
        ifAbsent: () => workout,
      );
    }
    return merged.values;
  }

  /// Opuszczone treningi po połączeniu. Tydzień, który jest w obu, bierze
  /// z nowszych danych, ale bez treningów zrobionych według starszych
  /// i z powodem, który podopieczny podał wcześniej.
  static List<SkippedWorkout> _mergedSkips(_Results older, _Results newer) {
    final newerWeeks = {
      for (final workout in newer.done) TrainingWeek.of(workout.startedAt),
      for (final workout in newer.skipped) workout.week,
    };
    final newerKeys = newer.done.map(_keyOf).toSet();
    final onlyOlder = [
      for (final workout in older.done)
        if (!newerKeys.contains(_keyOf(workout))) workout,
    ];
    bool isDone(SkippedWorkout skipped) => onlyOlder.any(
      (workout) =>
          workout.origin?.planId == skipped.planId &&
          workout.origin?.workoutName == skipped.workoutName &&
          skipped.week.contains(workout.startedAt),
    );
    return [
      for (final workout in older.skipped)
        if (!newerWeeks.contains(workout.week)) workout,
      for (final workout in newer.skipped)
        if (!isDone(workout))
          workout.reason != null
              ? workout
              : older.skipped.where(workout.isSameAs).firstOrNull ?? workout,
    ];
  }
}

typedef _Results = ({
  Iterable<CompletedWorkout> done,
  Iterable<SkippedWorkout> skipped,
});

/// Wyniki z wiadomości dopasowane do podopiecznych, których trener już ma.
class ReportImport {
  ReportImport._({
    required this.report,
    required this.known,
    required this.namesakes,
    required this._newId,
  });

  /// Nowa osoba dostanie identyfikator [newId].
  factory ReportImport.of(
    ClientReport report, {
    required List<Client> clients,
    required String newId,
  }) {
    final known = clients
        .where((client) => client.senderIds.contains(report.senderId))
        .firstOrNull;
    return ReportImport._(
      report: report,
      known: known,
      namesakes: known != null
          ? const []
          : [
              for (final client in clients)
                if (_sameName(client.name, report.name)) client,
            ],
      newId: newId,
    );
  }

  final ClientReport report;

  /// Podopieczny, od którego były już wyniki z tej samej aplikacji.
  final Client? known;

  /// Osoby o tym samym imieniu, ale z innej aplikacji. Podopieczny mógł
  /// zmienić telefon, więc trener wybiera, czy to ta sama osoba.
  final List<Client> namesakes;

  final String _newId;

  /// Czy wszystko z tej wiadomości trener już ma.
  bool get isKnown => switch (known) {
    final client? => client.receive(report).hasSameResultsAs(client),
    null => false,
  };

  /// Podopieczny po dodaniu wyników: dołączonych do [client] albo, przy
  /// `null`, nowa osoba.
  Client resultFor(Client? client) =>
      client?.receive(report) ?? Client.from(report, id: _newId);

  static bool _sameName(String first, String second) =>
      ClientReport._cleaned(first).toLowerCase() ==
      ClientReport._cleaned(second).toLowerCase();
}
