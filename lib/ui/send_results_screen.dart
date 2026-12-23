import 'dart:async';

import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../data/results_share.dart';
import '../domain/app_settings.dart';
import '../domain/client.dart';
import '../domain/completed_workout.dart';
import '../domain/errors.dart';
import '../domain/identifier.dart';
import '../domain/language.dart';
import '../domain/result_sharing.dart';
import '../domain/skipped_workout.dart';
import '../domain/trainer_results.dart';
import '../domain/training_week.dart';
import '../domain/week_results.dart';
import 'formatting.dart';
import 'results_outbox.dart';
import 'settings_controller.dart';
import 'theme.dart';
import 'widgets/async_content.dart';
import 'widgets/author_dialog.dart';
import 'widgets/completed_workout_card.dart';
import 'widgets/grouped_card.dart';
import 'widgets/heart_rate_sheet.dart';
import 'widgets/large_title_bar.dart';
import 'widgets/lighter_week_note.dart';
import 'widgets/note_dialog.dart';
import 'widgets/send_bar.dart';
import 'widgets/skip_reason_picker.dart';
import 'widgets/tile_description.dart';
import 'widgets/week_header.dart';

/// Podsumowanie tygodnia przed wysłaniem trenerowi: zrobione treningi
/// z komentarzami, opuszczone z powodami i wiadomość z kodem.
class SendResultsScreen extends StatefulWidget {
  const SendResultsScreen({
    super.key,
    required this.outbox,
    required this.planId,
    this.onlyReady = false,
  });

  final ResultsOutbox outbox;

  /// Plan od trenera, któremu idą wyniki (identyfikator u trenera).
  final String planId;

  /// Czy pokazać tylko skończone tygodnie. Bez tego także bieżący, w którym
  /// zostały jeszcze treningi.
  final bool onlyReady;

  static Route<void> route(
    ResultsOutbox outbox, {
    required String planId,
    bool onlyReady = false,
  }) => MaterialPageRoute(
    builder: (_) =>
        SendResultsScreen(outbox: outbox, planId: planId, onlyReady: onlyReady),
  );

  @override
  State<SendResultsScreen> createState() => _SendResultsScreenState();
}

class _SendResultsScreenState extends State<SendResultsScreen> {
  /// Wyniki są z chwili otwarcia ekranu, także po skopiowaniu wiadomości
  /// i dopisaniu komentarza.
  final _openedAt = clock.now();

  /// Zmiana wczytuje historię od nowa, np. z dopisanym komentarzem.
  int _version = 0;

  /// Tygodnie w wiadomości; `null`, dopóki dane się nie wczytają. Zostają te
  /// same po wysłaniu, choć nic już wtedy nie czeka.
  Set<TrainingWeek>? _chosen;

  /// Powyżej tylu znaków wiadomość trudno przesłać niektórymi komunikatorami.
  static const _longMessage = 4000;

  Set<TrainingWeek> _firstChoice(
    TrainerResults results,
    List<WeekResults> all,
  ) {
    final waiting = widget.onlyReady
        ? results.readyAt(_openedAt)
        : results.unsentAt(_openedAt);
    // Gdy wszystko już poszło, można wysłać ostatni tydzień jeszcze raz.
    return waiting.isEmpty
        ? {all.last.week}
        : {for (final week in waiting) week.week};
  }

  void _show(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  /// Zmienia ustawienia. Gdy zapis się nie uda, zmiana działa do zamknięcia
  /// aplikacji, a użytkownik widzi komunikat.
  Future<void> _change(AppSettings Function(AppSettings current) change) async {
    final settings = SettingsScope.of(context);
    try {
      await settings.change(change(settings.current));
    } on AppException catch (error) {
      if (mounted) _show(error.message);
    }
  }

  Future<void> _changeSharing(ResultSharing Function(ResultSharing) change) =>
      _change(
        (current) => current.withResultSharing(change(current.resultSharing)),
      );

  Future<void> _edit(
    CompletedWorkout workout,
    Future<CompletedWorkout?> Function(
      BuildContext context,
      CompletedWorkout workout,
      HistoryRepository history,
    )
    change,
  ) async {
    final changed = await change(context, workout, widget.outbox.history);
    if (changed != null && mounted) setState(() => _version++);
  }

  Future<void> _changeName() async {
    final name = await showAuthorDialog(
      context,
      initial: SettingsScope.of(context).current.authorName,
    );
    if (name == null || !mounted) return;
    await _change((current) => current.withAuthorName(name));
  }

  /// Wiadomość z tygodni [weeks]. Za pierwszym razem pyta o podpis i nadaje
  /// aplikacji losowy identyfikator, po którym trener rozpozna następne
  /// wyniki. `null`, gdy użytkownik zrezygnował z podpisu.
  ///
  /// Nie czeka na zapis ustawień, bo przeglądarka otwiera udostępnianie tylko
  /// tuż po dotknięciu przycisku.
  Future<String?> _prepare(List<WeekResults> weeks) async {
    final settings = SettingsScope.of(context);
    var name = settings.current.authorName;
    if (name.isEmpty) {
      final entered = await showAuthorDialog(context, isRequired: true);
      if (entered == null || !mounted) return null;
      name = entered;
    }
    unawaited(
      _change((current) {
        final sharing = current.resultSharing;
        return current
            .withAuthorName(name)
            .withResultSharing(
              sharing.senderId == null
                  ? sharing.withSenderId(randomIdentifier())
                  : sharing,
            );
      }),
    );
    return _messageFrom(weeks, settings.current);
  }

  String _messageFrom(List<WeekResults> weeks, AppSettings settings) =>
      resultsMessage(
        ClientReport.of(
          weeks,
          sharing: settings.resultSharing,
          name: settings.authorName,
          sentAt: _openedAt,
          zones: settings.heartRateZones,
        ),
        describeWeeks: formatWeeks,
      );

  /// Tętno mogło zostać dołączone już na tym ekranie, więc jest w wiadomości,
  /// choć ma późniejszą godzinę niż wyniki.
  Future<void> _markSent(TrainerResults results, List<WeekResults> weeks) =>
      _changeSharing(
        (sharing) => sharing.withSent(
          results.planIds,
          results
              .markOf(weeks.last.week, at: _openedAt)
              .withHeartRatesAt(clock.now()),
        ),
      );

  Future<void> _copy(TrainerResults results, List<WeekResults> weeks) async {
    final message = await _prepare(weeks);
    if (message == null) return;
    try {
      await widget.outbox.sharing.copy(message);
    } catch (_) {
      if (mounted) {
        _show(
          tr(
            'Nie udało się skopiować. Zezwól na dostęp do schowka i spróbuj '
                'ponownie.',
            'Could not copy. Allow clipboard access and try again.',
          ),
        );
      }
      return;
    }
    if (!mounted) return;
    await _markSent(results, weeks);
    if (!mounted) return;
    _show(
      tr(
        'Skopiowano wiadomość z wynikami. Wklej ją trenerowi.',
        'Message with the results copied. Paste it to your coach.',
      ),
    );
  }

  Future<void> _send(TrainerResults results, List<WeekResults> weeks) async {
    final message = await _prepare(weeks);
    if (message == null) return;
    final bool wasSent;
    try {
      wasSent = await widget.outbox.sharing.send(
        message,
        subject: tr('Wyniki treningów', 'Workout results'),
      );
    } on Exception {
      if (mounted) {
        _show(
          tr(
            'Nie udało się otworzyć udostępniania. Skopiuj wiadomość.',
            'Could not open sharing. Copy the message instead.',
          ),
        );
      }
      return;
    }
    if (!wasSent || !mounted) return;
    await _markSent(results, weeks);
    if (!mounted) return;
    _show(tr('Wyniki wysłane.', 'Results sent.'));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => AsyncContent<ResultsSource>(
    version: _version,
    load: widget.outbox.load,
    frame: _SummaryFrame.new,
    builder: (context, source) {
      final settings = SettingsScope.of(context).current;
      final results = source.forPlan(widget.planId, settings.resultSharing);
      final all = results?.weeksAt(_openedAt) ?? const <WeekResults>[];
      return results == null || all.isEmpty
          ? const _SummaryFrame(_NothingToSend())
          : _content(context, results, all, settings);
    },
  );

  Widget _content(
    BuildContext context,
    TrainerResults results,
    List<WeekResults> all,
    AppSettings settings,
  ) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final chosen = _chosen ??= _firstChoice(results, all);
    final weeks = [
      for (final week in all)
        if (chosen.contains(week.week)) week,
    ];
    final waiting = {for (final week in results.unsentAt(_openedAt)) week.week};
    final sentAt = weeks.any((week) => waiting.contains(week.week))
        ? null
        : settings.resultSharing.sent[widget.planId]?.at;
    return Scaffold(
      appBar: LargeTitleBar(title: _title),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 4, screenPadding, 24),
        children: [
          if (sentAt != null)
            InfoNote(
              icon: Icons.check_circle_outline_rounded,
              title: tr(
                'Wysłane ${formatDateTime(sentAt)}',
                'Sent ${formatDateTime(sentAt)}',
              ),
              text: tr(
                'Możesz wysłać jeszcze raz, np. gdy wiadomość nie dotarła. '
                    'U trenera nic się nie powtórzy.',
                'You can send it again, e.g. if the message did not arrive. '
                    'Nothing will be duplicated for your coach.',
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                [
                  if (results.trainer.isNotEmpty)
                    tr(
                      'Trener: ${results.trainer}.',
                      'Coach: ${results.trainer}.',
                    ),
                  tr(
                    'Komentarze i powody są opcjonalne.',
                    'Comments and reasons are optional.',
                  ),
                ].join(' '),
                style: muted,
              ),
            ),
          for (final week in weeks.reversed) ..._week(week),
          if (weeks.length < all.length)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(
                  () => _chosen = {for (final week in all) week.week},
                ),
                icon: const Icon(Icons.add_rounded),
                label: Text(
                  tr(
                    'Dołącz pozostałe tygodnie (${all.length - weeks.length})',
                    'Include the other weeks (${all.length - weeks.length})',
                  ),
                ),
              ),
            ),
          const SizedBox(height: 12),
          _options(settings, weeks),
          const SizedBox(height: 16),
          Text(
            tr(
              'Wyślij trenerowi całą wiadomość, np. WhatsAppem. W aplikacji '
                  'wybierze „Wklej kod” i ją wklei.',
              'Send your coach the whole message, e.g. on WhatsApp. In the '
                  'app they choose “Paste a code” and paste it.',
            ),
            style: muted,
          ),
          if (_lengthOf(weeks, settings) case final length
              when length > _longMessage) ...[
            const SizedBox(height: 8),
            Text(
              tr(
                'Wiadomość ma '
                    '${countOf(length, 'znak', 'znaki', 'znaków')}. Jeśli '
                    'komunikator ją podzieli albo utnie, wyślij ją e-mailem.',
                'The message has '
                    '${countOf(length, 'character', 'characters', 'characters')}. '
                    'If the messenger splits or cuts it, send it by e-mail.',
              ),
              style: muted,
            ),
          ],
        ],
      ),
      bottomNavigationBar: SendBar(
        onSend: widget.outbox.sharing.canSend
            ? () => _send(results, weeks)
            : null,
        onCopy: () => _copy(results, weeks),
      ),
    );
  }

  /// Długość wiadomości, także zanim użytkownik poda podpis.
  int _lengthOf(List<WeekResults> weeks, AppSettings settings) => _messageFrom(
    weeks,
    settings
        .withAuthorName(
          settings.authorName.isEmpty ? 'Jan Kowalski' : settings.authorName,
        )
        .withResultSharing(
          settings.resultSharing.senderId == null
              ? settings.resultSharing.withSenderId('0123456789abcdef')
              : settings.resultSharing,
        ),
  ).length;

  List<Widget> _week(WeekResults week) => [
    WeekHeader(week),
    for (final workout in week.done)
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: CompletedWorkoutCard(
          key: ValueKey(workout.startedAt),
          workout,
          onComment: () => _edit(workout, editWorkoutComment),
          onAttach: () => _edit(workout, editWorkoutHeartRate),
        ),
      ),
    if (week.isIdle)
      _SkippedCard(
        title: tr('Tydzień bez treningu', 'A week without workouts'),
        skipped: week.skipped,
        onChanged: _explain,
      )
    else
      for (final workout in week.skipped)
        _SkippedCard(
          title: workout.workoutName,
          skipped: [workout],
          onChanged: _explain,
        ),
  ];

  void _explain(List<SkippedWorkout> skipped, SkipReason? reason) =>
      _changeSharing((sharing) => sharing.withReason(skipped, reason));

  Widget _options(AppSettings settings, List<WeekResults> weeks) {
    final sharing = settings.resultSharing;
    final workouts = weeks.expand((week) => week.done);
    final hasBodyWeight = workouts.any(
      (workout) => workout.bodyWeightKg != null,
    );
    final hasHeartRate = workouts.any((workout) => workout.heartRate != null);
    return GroupedCard(
      children: [
        ListTile(
          title: Text(tr('Podpis', 'Signature')),
          subtitle: TileDescription(
            settings.authorName.isEmpty
                ? tr(
                    'Aplikacja zapyta o niego przed wysłaniem',
                    'The app will ask for it before sending',
                  )
                : settings.authorName,
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: _changeName,
        ),
        if (hasBodyWeight)
          SwitchListTile(
            contentPadding: const EdgeInsets.only(left: 18, right: 12),
            title: Text(tr('Wyślij też masę ciała', 'Also send body weight')),
            subtitle: TileDescription(
              tr(
                'Bez niej trener nie zobaczy wykresu i szacunku 1RM '
                    'w ćwiczeniach z masą ciała, np. w podciąganiu.',
                'Without it your coach will not see the chart and the '
                    'estimated 1RM in body-weight exercises, e.g. pull-ups.',
              ),
            ),
            value: sharing.includesBodyWeight,
            onChanged: (value) =>
                _changeSharing((sharing) => sharing.withBodyWeight(value)),
          ),
        if (hasHeartRate)
          SwitchListTile(
            contentPadding: const EdgeInsets.only(left: 18, right: 12),
            title: Text(tr('Wyślij też tętno', 'Also send heart rate')),
            subtitle: TileDescription(
              settings.heartRateZones == null
                  ? tr(
                      'Trener zobaczy wykres i analizę interwałów. Podaj '
                          'w ustawieniach tętno maksymalne, to zobaczy też '
                          'strefy.',
                      'Your coach will see the chart and the interval '
                          'analysis. Enter your maximum heart rate in the '
                          'settings and they will see the zones too.',
                    )
                  : tr(
                      'Trener zobaczy wykres, strefy i analizę interwałów.',
                      'Your coach will see the chart, the zones and the '
                          'interval analysis.',
                    ),
            ),
            value: sharing.includesHeartRate,
            onChanged: (value) =>
                _changeSharing((sharing) => sharing.withHeartRate(value)),
          ),
        SwitchListTile(
          contentPadding: const EdgeInsets.only(left: 18, right: 12),
          title: Text(tr('Przypominaj co tydzień', 'Remind me every week')),
          subtitle: TileDescription(
            tr(
              'Po ostatnim treningu tygodnia, a potem w zakładce Treningi, '
                  'dopóki nie wyślesz.',
              'After the last workout of the week, and then in the Workouts '
                  'tab until you send them.',
            ),
          ),
          value: sharing.reminds,
          onChanged: (value) =>
              _changeSharing((sharing) => sharing.withReminders(value)),
        ),
      ],
    );
  }
}

/// Opuszczony trening albo cały tydzień z wyborem powodu.
class _SkippedCard extends StatelessWidget {
  const _SkippedCard({
    required this.title,
    required this.skipped,
    required this.onChanged,
  });

  final String title;
  final List<SkippedWorkout> skipped;
  final void Function(List<SkippedWorkout> skipped, SkipReason? reason)
  onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(title, style: theme.textTheme.titleLarge),
              Text(
                tr('Nie zrobiony. Dlaczego?', 'Not done. Why?'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              SkipReasonPicker(
                reason: skipped.first.reason,
                onChanged: (reason) => onChanged(skipped, reason),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String get _title => tr('Podsumowanie tygodnia', 'Weekly summary');

/// Ekran, zanim wczytają się wyniki albo gdy ich nie ma.
class _SummaryFrame extends StatelessWidget {
  const _SummaryFrame(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: LargeTitleBar(title: _title),
    body: child,
  );
}

/// Plan od trenera, z którego nie było jeszcze treningu.
class _NothingToSend extends StatelessWidget {
  const _NothingToSend();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          tr(
            'Nie ma jeszcze ukończonych treningów z tego planu.',
            'There are no finished workouts from this plan yet.',
          ),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
