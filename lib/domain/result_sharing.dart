import 'completed_workout.dart';
import 'skipped_workout.dart';
import 'training_week.dart';

/// Ostatnia wysyłka: tydzień, do którego sięgała, i chwila, z której są
/// wyniki.
class SentMark {
  const SentMark({
    required this.week,
    required this.at,
    this.isWhole = true,
    DateTime? heartRatesAt,
  }) : heartRatesAt = heartRatesAt ?? at;

  final TrainingWeek week;
  final DateTime at;

  /// Tętno dołączone do tej chwili trener już ma. Bywa późniejsze niż [at],
  /// gdy plik dołączono do starszego tygodnia i wysłano go jeszcze raz.
  final DateTime heartRatesAt;

  /// Czy [week] był wtedy skończony. Tydzień wysłany wcześniej czeka na
  /// resztę treningów. Zapamiętuje się to, bo trener może później zmienić
  /// plan.
  final bool isWhole;

  /// Czy tydzień [other] poszedł w całości.
  bool closes(TrainingWeek other) =>
      other.isBefore(week) || (other == week && isWhole);

  /// Czy [workout] był w tej wysyłce. Trening skończony później, np.
  /// nadrobiony w sobotę po wysłaniu w piątek, jeszcze czeka.
  bool includes(CompletedWorkout workout) =>
      !TrainingWeek.of(workout.startedAt).isAfter(week) &&
      !workout.finishedAt.isAfter(at);

  /// Czy poszło też tętno, jeśli [workout] je ma.
  bool includesHeartRateOf(CompletedWorkout workout) =>
      !(workout.heartRate?.addedAt.isAfter(heartRatesAt) ?? false);

  SentMark withHeartRatesAt(DateTime heartRatesAt) => SentMark(
    week: week,
    at: at,
    isWhole: isWhole,
    heartRatesAt: heartRatesAt,
  );

  @override
  bool operator ==(Object other) =>
      other is SentMark &&
      other.week == week &&
      other.at == at &&
      other.isWhole == isWhole &&
      other.heartRatesAt == heartRatesAt;

  @override
  int get hashCode => Object.hash(week, at, isWhole, heartRatesAt);
}

/// Wysyłanie wyników trenerowi: kto wysyła, co wysyła i co już poszło.
/// Niezmienne: zmiana to nowy obiekt.
class ResultSharing {
  ResultSharing({
    this.senderId,
    this.includesBodyWeight = false,
    this.includesHeartRate = true,
    this.reminds = true,
    Map<String, SentMark> sent = const {},
    Iterable<SkippedWorkout> reasons = const [],
  }) : sent = Map.unmodifiable(sent),
       reasons = List.unmodifiable(reasons);

  const ResultSharing.none()
    : senderId = null,
      includesBodyWeight = false,
      includesHeartRate = true,
      reminds = true,
      sent = const {},
      reasons = const [];

  /// Losowy identyfikator tej aplikacji, po którym trener rozpoznaje kolejne
  /// wiadomości od tej samej osoby. `null` przed pierwszym wysłaniem.
  final String? senderId;

  /// Czy wysyłać też masę ciała. Domyślnie nie: to osobna zgoda.
  final bool includesBodyWeight;

  /// Czy wysyłać tętno. Domyślnie tak, bo ćwiczący sam dołącza każdy plik.
  final bool includesHeartRate;

  /// Czy po ostatnim treningu tygodnia przypominać o wysłaniu.
  final bool reminds;

  /// Ostatnia wysyłka dla każdego planu. Kluczem jest identyfikator planu
  /// u trenera.
  final Map<String, SentMark> sent;

  /// Opuszczone treningi z powodem, który podopieczny już wybrał. Zostają po
  /// wysłaniu, żeby były też w wiadomości wysłanej jeszcze raz.
  final List<SkippedWorkout> reasons;

  /// Czy trener dostał już [workout], razem z tętnem, jeśli ma je dostawać.
  bool wasSent(CompletedWorkout workout) {
    final mark = sent[workout.origin?.planId];
    return mark != null &&
        mark.includes(workout) &&
        (!includesHeartRate || mark.includesHeartRateOf(workout));
  }

  /// [workout] z zapamiętanym powodem.
  SkippedWorkout explained(SkippedWorkout workout) =>
      reasons.where(workout.isSameAs).firstOrNull ?? workout;

  ResultSharing withSenderId(String id) => _copy(senderId: id);

  ResultSharing withBodyWeight(bool included) =>
      _copy(includesBodyWeight: included);

  ResultSharing withHeartRate(bool included) =>
      _copy(includesHeartRate: included);

  ResultSharing withReminders(bool on) => _copy(reminds: on);

  /// Ten sam [reason] dla opuszczonych treningów [workouts]; `null` go
  /// usuwa.
  ResultSharing withReason(
    Iterable<SkippedWorkout> workouts,
    SkipReason? reason,
  ) => _copy(
    reasons: [
      for (final known in reasons)
        if (!workouts.any(known.isSameAs)) known,
      if (reason != null)
        for (final workout in workouts) workout.withReason(reason),
    ],
  );

  /// Po wysłaniu wyników z planów [planIds] do tygodnia [mark] włącznie.
  /// Ponowne wysłanie starszych tygodni nie cofa znacznika, tylko zapamiętuje,
  /// że poszło dołączone do nich tętno.
  ResultSharing withSent(Iterable<String> planIds, SentMark mark) => _copy(
    sent: {
      ...sent,
      for (final id in planIds)
        if (sent[id] case final known? when known.week.isAfter(mark.week))
          id: known.withHeartRatesAt(mark.heartRatesAt)
        else
          id: mark,
    },
  );

  ResultSharing _copy({
    String? senderId,
    bool? includesBodyWeight,
    bool? includesHeartRate,
    bool? reminds,
    Map<String, SentMark>? sent,
    List<SkippedWorkout>? reasons,
  }) => ResultSharing(
    senderId: senderId ?? this.senderId,
    includesBodyWeight: includesBodyWeight ?? this.includesBodyWeight,
    includesHeartRate: includesHeartRate ?? this.includesHeartRate,
    reminds: reminds ?? this.reminds,
    sent: sent ?? this.sent,
    reasons: reasons ?? this.reasons,
  );

  @override
  bool operator ==(Object other) =>
      other is ResultSharing &&
      other.senderId == senderId &&
      other.includesBodyWeight == includesBodyWeight &&
      other.includesHeartRate == includesHeartRate &&
      other.reminds == reminds &&
      other.sent.length == sent.length &&
      other.sent.entries.every((entry) => sent[entry.key] == entry.value) &&
      other.reasons.length == reasons.length &&
      other.reasons.indexed.every((entry) => entry.$2 == reasons[entry.$1]);

  @override
  int get hashCode => Object.hash(
    senderId,
    includesBodyWeight,
    includesHeartRate,
    reminds,
    Object.hashAllUnordered(sent.keys),
    Object.hashAll(reasons),
  );
}
