import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../data/plan_share.dart';
import '../domain/errors.dart';
import '../domain/language.dart';
import '../domain/workout.dart';
import 'formatting.dart';
import 'settings_controller.dart';
import 'text_sharing.dart';
import 'theme.dart';
import 'widgets/author_dialog.dart';
import 'widgets/grouped_card.dart';
import 'widgets/large_title_bar.dart';
import 'widgets/tile_description.dart';

/// Udostępnianie planu klientowi: wiadomość z kodem do wysłania albo
/// skopiowania.
class SharePlanScreen extends StatefulWidget {
  const SharePlanScreen({super.key, required this.plan, required this.sharing});

  final TrainingPlan plan;
  final TextSharing sharing;

  @override
  State<SharePlanScreen> createState() => _SharePlanScreenState();
}

class _SharePlanScreenState extends State<SharePlanScreen> {
  /// Jedna data na cały ekran, żeby skopiowana i wysłana wiadomość były
  /// tą samą wersją planu.
  final _sharedAt = clock.now();

  bool _askedForAuthor = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Za pierwszym razem od razu pyta o podpis, który zostaje w ustawieniach.
    if (!_askedForAuthor && _author.isEmpty) {
      _askedForAuthor = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _changeAuthor());
    }
  }

  String get _author => SettingsScope.of(context).current.authorName;

  String get _message =>
      planShareMessage(widget.plan, sharedAt: _sharedAt, author: _author);

  Future<void> _changeAuthor() async {
    if (!mounted) return;
    final settings = SettingsScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final name = await showAuthorDialog(
      context,
      initial: settings.current.authorName,
    );
    if (name == null) return;
    try {
      await settings.change(settings.current.withAuthorName(name));
    } on AppException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _copy() async {
    final messenger = ScaffoldMessenger.of(context);
    String result;
    try {
      await widget.sharing.copy(_message);
      result = tr(
        'Skopiowano wiadomość z kodem. Wklej ją klientowi.',
        'Message with the code copied. Paste it to your client.',
      );
    } catch (_) {
      result = tr(
        'Nie udało się skopiować. Zezwól na dostęp do schowka i spróbuj '
            'ponownie.',
        'Could not copy. Allow clipboard access and try again.',
      );
    }
    messenger.showSnackBar(SnackBar(content: Text(result)));
  }

  Future<void> _send() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.sharing.send(
        _message,
        subject: tr(
          'Plan treningowy: ${widget.plan.name}',
          'Training plan: ${widget.plan.name}',
        ),
      );
    } on Exception {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            tr(
              'Nie udało się otworzyć udostępniania. Skopiuj wiadomość.',
              'Could not open sharing. Copy the message instead.',
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final plan = widget.plan;
    final author = _author;
    final exercises = plan.workouts.fold(
      0,
      (count, workout) => count + workout.steps.length,
    );
    return Scaffold(
      appBar: LargeTitleBar(title: tr('Udostępnij plan', 'Share plan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 4, screenPadding, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(plan.name, style: theme.textTheme.titleLarge),
                  if (plan.description.isNotEmpty)
                    Text(plan.description, style: muted),
                  Text(
                    [
                      countOf(
                        plan.workouts.length,
                        tr('trening', 'workout'),
                        tr('treningi', 'workouts'),
                        tr('treningów', 'workouts'),
                      ),
                      countOf(
                        exercises,
                        tr('ćwiczenie', 'exercise'),
                        tr('ćwiczenia', 'exercises'),
                        tr('ćwiczeń', 'exercises'),
                      ),
                    ].join(' · '),
                    style: muted,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          GroupedCard(
            children: [
              ListTile(
                title: Text(tr('Podpis', 'Signature')),
                subtitle: TileDescription(
                  author.isEmpty
                      ? tr(
                          'Brak: klient nie zobaczy, od kogo jest plan',
                          'None: the client will not see who the plan is from',
                        )
                      : author,
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: _changeAuthor,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            tr(
              'Wyślij klientowi całą wiadomość, np. WhatsAppem. W aplikacji '
                  'wybierze „Dodaj plan z kodu” i ją wklei. Gdy zmienisz plan, '
                  'udostępnij go jeszcze raz: u klienta plan się zaktualizuje, '
                  'a historia treningów zostanie.',
              'Send your client the whole message, e.g. on WhatsApp. In '
                  'the app they choose “Add a plan from a code” and paste '
                  'it. When you change the plan, share it again: the '
                  'client’s plan will update and their workout history will '
                  'stay.',
            ),
            style: muted,
          ),
          const SizedBox(height: 8),
          Text(
            tr(
              'Wiadomość ma '
                  '${countOf(_message.length, 'znak', 'znaki', 'znaków')}.',
              'The message has '
                  '${countOf(_message.length, 'character', 'characters', 'characters')}.',
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(screenPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            if (widget.sharing.canSend)
              FilledButton.icon(
                onPressed: _send,
                style: FilledButton.styleFrom(minimumSize: const Size(64, 56)),
                icon: const Icon(Icons.ios_share_rounded),
                label: Text(tr('Wyślij…', 'Send…')),
              ),
            // Na komputerze kopiowanie jest jedynym sposobem, więc jest
            // głównym przyciskiem.
            if (widget.sharing.canSend)
              FilledButton.tonalIcon(
                onPressed: _copy,
                style: FilledButton.styleFrom(minimumSize: const Size(64, 56)),
                icon: const Icon(Icons.copy_rounded),
                label: Text(tr('Kopiuj wiadomość', 'Copy message')),
              )
            else
              FilledButton.icon(
                onPressed: _copy,
                style: FilledButton.styleFrom(minimumSize: const Size(64, 56)),
                icon: const Icon(Icons.copy_rounded),
                label: Text(tr('Kopiuj wiadomość', 'Copy message')),
              ),
          ],
        ),
      ),
    );
  }
}
