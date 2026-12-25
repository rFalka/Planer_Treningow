import '../domain/language.dart';
import '../domain/training_plan.dart';
import 'json_fields.dart';
import 'plan_json.dart';
import 'share_code.dart';

/// Plan odczytany z kodu. Jego `id` to identyfikator planu u trenera.
typedef SharedPlan = ({TrainingPlan plan, PlanSource source});

/// Kod planu od trenera, „PLANER1.….”.
class PlanCode extends ShareCode<SharedPlan> {
  const PlanCode();

  @override
  String get marker => 'PLANER';

  /// Wersja 2 z aplikacji 0.3.4 dodała tygodnie i trening wytrzymałościowy,
  /// 3 z 0.3.7 techniki specjalistyczne i różną liczbę serii na stronę, 4
  /// z 0.4.0 nowe elementy protokołu i stały ciężar serii rozgrzewkowych, a 5
  /// z 0.5.0 piramidę i sumę powtórzeń.
  @override
  int get version => 5;

  @override
  int versionFor(SharedPlan content) => codeVersionOf(content.plan);

  @override
  String get missingMessage => tr(
    'W tym tekście nie ma kodu planu. Wklej całą wiadomość od trenera.',
    'There is no plan code in this text. Paste the whole '
        'message from your coach.',
  );

  @override
  String get incompleteMessage => tr(
    'Kod jest niepełny albo uszkodzony. Skopiuj całą wiadomość od trenera '
        'jeszcze raz.',
    'The code is incomplete or damaged. Copy the whole message from your '
        'coach again.',
  );

  @override
  Map<String, Object?> toJson(SharedPlan content) => {
    // Plan od trenera udostępnia się jako jego własny, bez śladu źródła.
    'plan': planToJson(
      content.plan.ownCopy(id: content.plan.id, name: content.plan.name),
    ),
    'sharedAt': content.source.sharedAt.toUtc().toIso8601String(),
    if (content.source.author.isNotEmpty) 'author': content.source.author,
  };

  @override
  SharedPlan fromFields(JsonFields fields) {
    final plan = planFromFields(fields.object('plan'));
    return (
      plan: plan,
      source: PlanSource(
        originId: plan.id,
        sharedAt: fields.dateTime('sharedAt'),
        author: fields.optionalText('author') ?? '',
      ),
    );
  }
}

/// Kod planu do wysłania klientowi.
String encodePlanCode(
  TrainingPlan plan, {
  required DateTime sharedAt,
  String author = '',
}) => const PlanCode().encode((
  plan: plan,
  source: PlanSource(
    originId: plan.id,
    sharedAt: sharedAt,
    author: author.trim(),
  ),
));

/// Wiadomość dla klienta: kilka słów, jak dodać plan, a na końcu kod.
String planShareMessage(
  TrainingPlan plan, {
  required DateTime sharedAt,
  String author = '',
}) => [
  tr(
    'Plan treningowy „${plan.name}”'
        '${author.trim().isEmpty ? '' : ' od ${author.trim()}'}.',
    'Training plan '
        '“${plan.name}”${author.trim().isEmpty ? '' : ' from ${author.trim()}'}.',
  ),
  tr(
    'Żeby go dodać: Planer Treningów → Treningi → „Wklej kod” → wklej całą '
        'tę wiadomość.',
    'To add it: Planer Treningów → Workouts → “Paste a code” → paste this '
        'whole message.',
  ),
  '',
  encodePlanCode(plan, sharedAt: sharedAt, author: author),
].join('\n');

/// Odczytuje plan z tekstu z kodem.
SharedPlan decodePlanCode(String text) => const PlanCode().decode(text);

/// Co stanie się po dodaniu planu z kodu.
enum PlanImportKind {
  /// Nowy plan.
  added,

  /// Nowsza wersja planu, który już jest.
  updated,

  /// Ta sama wersja, którą już się ma.
  same,

  /// Starsza wersja niż ta, którą się ma.
  older,
}

/// Plan z kodu przygotowany do zapisu: nowy albo zastępujący poprzednią
/// wersję od tego samego trenera.
class PlanImport {
  PlanImport._({required this.plan, required this.existing});

  /// Dopasowuje plan z kodu do planów użytkownika. Nowy plan dostaje
  /// [newId], a aktualizacja zachowuje identyfikator poprzedniej wersji.
  factory PlanImport.of(
    SharedPlan shared, {
    required List<TrainingPlan> ownPlans,
    required String newId,
  }) {
    final existing = ownPlans
        .where((plan) => plan.source?.originId == shared.source.originId)
        .firstOrNull;
    return PlanImport._(
      plan: shared.plan.receivedFrom(
        shared.source,
        id: existing?.id ?? newId,
        schedule: existing?.schedule,
      ),
      existing: existing,
    );
  }

  /// Plan do zapisania, już z informacją o trenerze.
  final TrainingPlan plan;

  /// Poprzednia wersja tego planu; `null`, gdy plan jest nowy.
  final TrainingPlan? existing;

  PlanSource get source => plan.source!;

  PlanImportKind get kind {
    final previous = existing?.source?.sharedAt;
    if (previous == null) return PlanImportKind.added;
    final comparison = source.sharedAt.compareTo(previous);
    return comparison > 0
        ? PlanImportKind.updated
        : comparison == 0
        ? PlanImportKind.same
        : PlanImportKind.older;
  }
}
