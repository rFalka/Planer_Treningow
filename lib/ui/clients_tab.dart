import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/client_repository.dart';
import '../data/plan_repository.dart';
import '../domain/client.dart';
import '../domain/language.dart';
import 'client_screen.dart';
import 'formatting.dart';
import 'paste_code_screen.dart';
import 'text_sharing.dart';
import 'theme.dart';
import 'widgets/async_content.dart';
import 'widgets/circle_button.dart';
import 'widgets/damage_notice.dart';
import 'widgets/large_title_bar.dart';
import 'widgets/tile_description.dart';
import 'widgets/week_header.dart';

/// Podopieczni trenera z wynikami, które przysłali.
class ClientsTab extends StatefulWidget {
  const ClientsTab({
    super.key,
    required this.clients,
    required this.plans,
    required this.sharing,
  });

  final ClientRepository clients;
  final EditablePlanRepository plans;
  final TextSharing sharing;

  @override
  State<ClientsTab> createState() => _ClientsTabState();
}

class _ClientsTabState extends State<ClientsTab> {
  /// Zwiększenie numeru wczytuje podopiecznych od nowa.
  int _version = 0;
  late final StreamSubscription<void> _changes;

  @override
  void initState() {
    super.initState();
    _changes = widget.clients.changes.listen((_) {
      if (mounted) setState(() => _version++);
    });
  }

  @override
  void dispose() {
    unawaited(_changes.cancel());
    super.dispose();
  }

  void _paste() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PasteCodeScreen(
        plans: widget.plans,
        clients: widget.clients,
        sharing: widget.sharing,
      ),
    ),
  );

  void _open(Client client) => Navigator.of(context).push(
    ClientScreen.route(client, clients: widget.clients, plans: widget.plans),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: LargeTitleBar(
      title: tr('Podopieczni', 'Clients'),
      canGoBack: false,
      actions: [
        CircleButton(
          icon: Icons.move_to_inbox_rounded,
          tooltip: tr('Wklej wyniki', 'Paste results'),
          color: Theme.of(context).colorScheme.tertiary,
          onPressed: _paste,
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(screenPadding, 4, screenPadding, 24),
      children: [
        DamageNotice(
          key: ValueKey(_version),
          source: widget.clients,
          describe: (count) => countOf(
            count,
            tr('podopieczny', 'client'),
            tr('podopieczni', 'clients'),
            tr('podopiecznych', 'clients'),
          ),
        ),
        AsyncContent<List<Client>>(
          version: _version,
          load: widget.clients.loadAll,
          builder: (_, clients) => clients.isEmpty
              ? _NoClients(onPaste: _paste)
              : Column(
                  spacing: 10,
                  children: [
                    for (final client in clients)
                      _ClientCard(client, onOpen: () => _open(client)),
                  ],
                ),
        ),
      ],
    ),
  );
}

class _ClientCard extends StatelessWidget {
  const _ClientCard(this.client, {required this.onOpen});

  final Client client;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.fromLTRB(18, 8, 12, 8),
      title: Text(client.name, style: Theme.of(context).textTheme.titleLarge),
      subtitle: TileDescription(
        [
          if (client.weeks.firstOrNull case final week?)
            '${formatWeek(week.week)} · ${describeAttendance([week])}',
          tr(
            'Ostatnie wyniki: ${formatShortDate(client.lastReportAt)}',
            'Latest results: ${formatShortDate(client.lastReportAt)}',
          ),
        ].join('\n'),
      ),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onOpen,
    ),
  );
}

/// Skąd biorą się wyniki, zanim przyjdą pierwsze.
class _NoClients extends StatelessWidget {
  const _NoClients({required this.onPaste});

  final VoidCallback onPaste;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Text(
              tr('Wyniki od podopiecznych', 'Results from your clients'),
              style: theme.textTheme.headlineSmall,
            ),
            Text(
              tr(
                'Udostępnij plan. Po ostatnim treningu tygodnia aplikacja '
                    'przypomni podopiecznemu, żeby wysłał Ci wiadomość '
                    'z wynikami. Wklej ją tutaj, a zobaczysz jego treningi, '
                    'komentarze i postępy.',
                'Share a plan. After the last workout of the week the app '
                    'reminds your client to send you a message with the '
                    'results. Paste it here to see their workouts, comments '
                    'and progress.',
              ),
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: onPaste,
              icon: const Icon(Icons.content_paste_rounded),
              label: Text(tr('Wklej wyniki', 'Paste results')),
            ),
          ],
        ),
      ),
    );
  }
}
