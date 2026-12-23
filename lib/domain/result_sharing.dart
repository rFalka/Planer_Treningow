import 'completed_workout.dart';
import 'skipped_workout.dart';
import 'training_week.dart';

/// Ostatnia wysyłka: tydzień, do którego sięgała, i chwila, z której są
/// wyniki.
class SentMark {
  const SentMark({required this.week, required this.at, this.isWhole = true});

  final TrainingWeek week;
  final DateTime at;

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

  @override
  bool operator ==(Object other) =>
      other is SentMark &&
      other.week == week &&
      other.at == at &&
      other.isWhole == isWhole;

  @override
  int get hashCode => Object.hash(week, at, isWhole);
}

/// Wysyłanie wyników trenerowi: kto wysyła, co wysyła i co już poszło.
/// Niezmienne: zmiana to nowy obiekt.
class ResultSharing {
  ResultSharing({
    this.senderId,
    this.includesBodyWeight = false,
    this.reminds = true,
    Map<String, SentMark> sent = const {},
    Iterable<SkippedWorkout> reasons = const [],
  }) : sent = Map.unmodifiable(sent),
       reasons = List.unmodifiable(reasons);

  const ResultSharing.none()
    : senderId = null,
      includesBodyWeight = false,
      reminds = true,
      sent = const {},
      reasons = const [];

  /// Losowy identyfikator tej aplikacji, po którym trener rozpoznaje kolejne
  /// wiadomości od tej samej osoby. `null` przed pierwszym wysłaniem.
  final String? senderId;

  /// Czy wysyłać też masę ciała. Domyślnie nie: to osobna zgoda.
  final bool includesBodyWeight;

  /// Czy po ostatnim treningu tygodnia przypominać o wysłaniu.
  final bool reminds;

  /// Ostatnia wysyłka dla każdego planu. Kluczem jest identyfikator planu
  /// u trenera.
  final Map<String, SentMark> sent;

  /// Opuszczone treningi z powodem, który podopieczny już wybrał. Zostają po
  /// wysłaniu, żeby były też w wiadomości wysłanej jeszcze raz.
  final List<SkippedWorkout> reasons;

  /// Czy trener dostał już [workout].
  bool wasSent(CompletedWorkout workout) =>
      sent[workout.assigned?.planId]?.includes(workout) ?? false;

  /// [workout] z zapamiętanym powodem.
  SkippedWorkout explained(SkippedWorkout workout) =>
      reasons.where(workout.isSameAs).firstOrNull ?? workout;

  ResultSharing withSenderId(String id) => _copy(senderId: id);

  ResultSharing withBodyWeight(bool included) =>
      _copy(includesBodyWeight: included);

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
  /// Ponowne wysłanie starszych tygodni nie cofa znacznika.
  ResultSharing withSent(Iterable<String> planIds, SentMark mark) => _copy(
    sent: {
      ...sent,
      for (final id in planIds)
        if (sent[id] case final known? when known.week.isAfter(mark.week))
          id: known
        else
          id: mark,
    },
  );

  ResultSharing _copy({
    String? senderId,
    bool? includesBodyWeight,
    bool? reminds,
    Map<String, SentMark>? sent,
    List<SkippedWorkout>? reasons,
  }) => ResultSharing(
    senderId: senderId ?? this.senderId,
    includesBodyWeight: includesBodyWeight ?? this.includesBodyWeight,
    reminds: reminds ?? this.reminds,
    sent: sent ?? this.sent,
    reasons: reasons ?? this.reasons,
  );

  @override
  bool operator ==(Object other) =>
      other is ResultSharing &&
      other.senderId == senderId &&
      other.includesBodyWeight == includesBodyWeight &&
      other.reminds == reminds &&
      other.sent.length == sent.length &&
      other.sent.entries.every((entry) => sent[entry.key] == entry.value) &&
      other.reasons.length == reasons.length &&
      other.reasons.indexed.every((entry) => entry.$2 == reasons[entry.$1]);

  @override
  int get hashCode => Object.hash(
    senderId,
    includesBodyWeight,
    reminds,
    Object.hashAllUnordered(sent.keys),
    Object.hashAll(reasons),
  );
}
