import 'package:material_ui/material_ui.dart';

import '../domain/effort_scale.dart';
import '../domain/errors.dart';
import '../domain/language.dart';
import 'text_sharing.dart';
import 'theme.dart';
import 'widgets/large_title_bar.dart';
import 'widgets/section_card.dart';
import 'widgets/segmented_pills.dart';

/// Przelicznik RPE i RIR: zapis z planu w jedną albo drugą stronę i cała
/// skala z opisami.
class EffortScaleScreen extends StatefulWidget {
  const EffortScaleScreen({super.key, required this.sharing});

  /// Do kopiowania wyniku.
  final TextSharing sharing;

  @override
  State<EffortScaleScreen> createState() => _EffortScaleScreenState();
}

class _EffortScaleScreenState extends State<EffortScaleScreen> {
  final _text = TextEditingController();
  EffortUnit _from = EffortUnit.rpe;

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// Wynik staje się nowym zapisem, żeby po zmianie kierunku nie wpisywać go
  /// od nowa.
  void _changeDirection(EffortUnit from) {
    if (from == _from) return;
    String? converted;
    try {
      converted = _from.convert(_text.text);
    } on ValidationException {
      // Pusty albo niedokończony zapis zostaje bez zmian.
    }
    setState(() => _from = from);
    if (converted != null) _text.text = converted;
  }

  Future<void> _copy(String result) async {
    final messenger = ScaffoldMessenger.of(context);
    String message;
    try {
      await widget.sharing.copy(result);
      message = tr('Skopiowano: $result', 'Copied: $result');
    } catch (_) {
      message = tr(
        'Nie udało się skopiować. Zezwól na dostęp do schowka i spróbuj '
            'ponownie.',
        'Could not copy. Allow clipboard access and try again.',
      );
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: LargeTitleBar(title: tr('RIR i RPE', 'RIR and RPE')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(screenPadding, 8, screenPadding, 24),
      children: [
        SegmentedPills(
          labels: [
            for (final unit in EffortUnit.values)
              '${unit.label} → ${unit.other.label}',
          ],
          selected: _from.index,
          onSelected: (index) => _changeDirection(EffortUnit.values[index]),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _text,
          decoration: InputDecoration(
            labelText: tr(
              '${_from.label} z planu',
              '${_from.label} from the plan',
            ),
            floatingLabelBehavior: FloatingLabelBehavior.always,
            hintText: _from == EffortUnit.rpe
                ? tr('np. 7-8-9', 'e.g. 7-8-9')
                : tr('np. 3-2-1', 'e.g. 3-2-1'),
          ),
        ),
        const SizedBox(height: 12),
        if (_text.text.trim().isNotEmpty) ...[
          _result(Theme.of(context)),
          const SizedBox(height: 12),
        ],
        _scale(Theme.of(context)),
      ],
    ),
  );

  Widget _result(ThemeData theme) {
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final String result;
    try {
      result = _from.convert(_text.text);
    } on ValidationException catch (error) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(error.message, style: muted),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 8, 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(_from.other.label, style: muted),
                  Text(result, style: theme.textTheme.displaySmall),
                  if (_from.hasHalves(_text.text))
                    Text(
                      tr(
                        'Przy połówkach liczą się powtórzenia, których jest '
                            'się pewnym.',
                        'With halves only the reps you are sure of count.',
                      ),
                      style: muted,
                    ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => _copy(result),
              tooltip: tr('Kopiuj wynik', 'Copy the result'),
              icon: const Icon(Icons.copy_rounded),
            ),
          ],
        ),
      ),
    );
  }

  Widget _scale(ThemeData theme) {
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    Widget row(Widget rpe, Widget reserve, Widget description) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          SizedBox(width: 44, child: rpe),
          SizedBox(width: 44, child: reserve),
          Expanded(child: description),
        ],
      ),
    );
    final number = theme.textTheme.titleMedium;
    return SectionCard(
      title: tr('Skala', 'Scale'),
      note: tr(
        'Skala RPE oparta na zapasie powtórzeń (Zourdos i in. 2016). Zapas '
            'najłatwiej ocenić blisko upadku. W badaniach ludzie zwykle '
            'zaniżali go o około 1 powtórzenie (Halperin i in. 2022).',
        'The RPE scale based on reps in reserve (Zourdos et al. 2016). The '
            'reserve is easiest to judge close to failure. In studies people '
            'usually underestimated it by about 1 rep (Halperin et al. 2022).',
      ),
      children: [
        Column(
          children: [
            row(
              Text('RPE', style: muted),
              Text('RIR', style: muted),
              const SizedBox(),
            ),
            for (final level in effortScale) ...[
              const Divider(indent: 0),
              row(
                Text(level.rpe, style: number),
                Text(level.reserve, style: number),
                Text(level.description, style: theme.textTheme.bodyMedium),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
