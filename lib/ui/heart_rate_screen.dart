import 'package:material_ui/material_ui.dart';

import '../domain/errors.dart';
import '../domain/heart_rate_zones.dart';
import '../domain/language.dart';
import 'settings_controller.dart';
import 'theme.dart';
import 'widgets/grouped_card.dart';
import 'widgets/large_title_bar.dart';
import 'widgets/number_field.dart';
import 'widgets/tile_description.dart';

/// Tętno maksymalne i granice stref, policzone albo przepisane z zegarka:
/// własne z ustawień albo podopiecznego u trenera.
class HeartRateScreen extends StatefulWidget {
  const HeartRateScreen({
    super.key,
    required this.zones,
    required this.onSave,
    this.owner,
  });

  final HeartRateZones? zones;

  /// Zapisuje strefy; `null` je usuwa.
  final Future<void> Function(HeartRateZones? zones) onSave;

  /// Czyje to strefy; `null`, gdy własne.
  final String? owner;

  static Route<void> route({
    required HeartRateZones? zones,
    required Future<void> Function(HeartRateZones? zones) onSave,
    String? owner,
  }) => MaterialPageRoute(
    builder: (_) => HeartRateScreen(zones: zones, onSave: onSave, owner: owner),
  );

  /// Własne strefy z ustawień.
  static Route<void> own(BuildContext context) {
    final settings = SettingsScope.of(context);
    return route(
      zones: settings.current.heartRateZones,
      onSave: (zones) =>
          settings.change(settings.current.withHeartRateZones(zones)),
    );
  }

  @override
  State<HeartRateScreen> createState() => _HeartRateScreenState();
}

class _HeartRateScreenState extends State<HeartRateScreen> {
  final _max = TextEditingController();
  final _starts = [
    for (var zone = 1; zone <= HeartRateZones.count; zone++)
      TextEditingController(),
  ];
  bool _isCustom = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.zones case final zones?) {
      _max.text = '${zones.max}';
      _isCustom = zones.isCustom;
      _show(zones.starts);
    }
    _max.addListener(_recalculate);
  }

  @override
  void dispose() {
    _max.dispose();
    for (final controller in _starts) {
      controller.dispose();
    }
    super.dispose();
  }

  void _show(List<int> starts) {
    for (final (index, start) in starts.indexed) {
      _starts[index].text = '$start';
    }
  }

  /// Policzone granice idą za tętnem maksymalnym, przepisane zostają.
  void _recalculate() => setState(() {
    _error = null;
    if (_isCustom) return;
    final max = int.tryParse(_max.text);
    if (max != null && max >= HeartRateZones.minMax) {
      _show(HeartRateZones.startsFor(max));
    }
  });

  HeartRateZones _build() {
    final max = int.tryParse(_max.text.trim()) ?? 0;
    return _isCustom
        ? HeartRateZones(max, [
            for (final controller in _starts)
              int.tryParse(controller.text.trim()) ?? 0,
          ])
        : HeartRateZones.fromMax(max);
  }

  Future<void> _save(HeartRateZones? Function() zones) async {
    try {
      await widget.onSave(zones());
    } on AppException catch (error) {
      if (mounted) setState(() => _error = error.message);
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  /// Zakresy z wpisanych liczb; puste, dopóki liczby są błędne.
  HeartRateZones? get _preview {
    try {
      return _build();
    } on ValidationException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final zones = _preview;
    return Scaffold(
      appBar: LargeTitleBar(
        title: tr('Strefy tętna', 'Heart rate zones'),
        bottom: switch (widget.owner) {
          final owner? => TitleCaption(owner),
          null => null,
        },
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 4, screenPadding, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  NumberField(
                    label: tr('Tętno maksymalne', 'Maximum heart rate'),
                    controller: _max,
                    startValue: 190,
                  ),
                  Text(
                    tr(
                      'Najlepiej zmierzone na treningu albo z zegarka. Wzór '
                          '„220 minus wiek” potrafi się mylić o 10 i więcej '
                          'uderzeń.',
                      'Best measured in training or taken from your watch. The '
                          '“220 minus age” formula can be off by 10 beats or '
                          'more.',
                    ),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          GroupedCard(
            children: [
              SwitchListTile(
                contentPadding: const EdgeInsets.only(left: 18, right: 12),
                title: Text(tr('Granice z zegarka', 'Limits from a watch')),
                subtitle: TileDescription(
                  tr(
                    'Wyłączone: strefy od 50, 60, 70, 80 i 90% tętna '
                        'maksymalnego.',
                    'Off: zones start at 50, 60, 70, 80 and 90% of the maximum '
                        'heart rate.',
                  ),
                ),
                value: _isCustom,
                onChanged: (value) {
                  _isCustom = value;
                  _recalculate();
                },
              ),
              for (var zone = 1; zone <= HeartRateZones.count; zone++)
                _isCustom ? _zoneField(zone) : _zoneRow(theme, zone, zones),
            ],
          ),
          if (widget.zones != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: TextButton(
                onPressed: () => _save(() => null),
                child: Text(tr('Usuń strefy', 'Remove the zones')),
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(screenPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            // Nad przyciskiem, bo pod listą nie byłoby go widać.
            if (_error case final error?)
              Text(
                error,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            FilledButton(
              onPressed: () => _save(_build),
              style: FilledButton.styleFrom(minimumSize: const Size(64, 58)),
              child: Text(tr('Zapisz', 'Save')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _zoneRow(ThemeData theme, int zone, HeartRateZones? zones) => ListTile(
    title: Text('Z$zone'),
    trailing: Text(
      zones == null ? '–' : formatHeartRate(zones.rangeOf(zone)),
      style: theme.textTheme.bodyLarge,
    ),
  );

  Widget _zoneField(int zone) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 8, 14, 8),
    child: NumberField(
      label: tr('Z$zone od', 'Z$zone from'),
      controller: _starts[zone - 1],
      startValue: 100,
    ),
  );
}
