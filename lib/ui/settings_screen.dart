import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:clock/clock.dart';

import '../data/backup.dart';
import '../domain/app_settings.dart';
import '../domain/errors.dart';
import '../domain/formatting.dart';
import '../domain/language.dart';
import 'file_exchange.dart';
import 'formatting.dart';
import 'palette.dart';
import 'settings_controller.dart';
import 'theme.dart';
import 'widgets/confirm_dialog.dart';
import 'widgets/countdown_ring.dart';
import 'widgets/endurance_settings.dart';
import 'widgets/grouped_card.dart';
import 'widgets/author_dialog.dart';
import 'widgets/large_title_bar.dart';
import 'widgets/segmented_pills.dart';
import 'widgets/tile_description.dart';
import 'widgets/value_stepper.dart';

/// Ustawienia aplikacji. Każda zmiana działa od razu.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.backup});

  final BackupService backup;

  Future<void> _saveBackup(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final files = FilesScope.of(context);
    try {
      final now = clock.now();
      final copy = await backup.create(
        sharing: SettingsScope.of(context).current.resultSharing,
      );
      final date = now.toIso8601String().substring(0, 10);
      final saved = await files.save(
        'planer-kopia-$date.json',
        encodeBackup(copy, createdAt: now),
      );
      if (!saved) return;
      final damaged = await backup.countDamaged();
      _show(
        messenger,
        tr(
          'Zapisano kopię. Plany: ${copy.plans.length}, '
              'treningi w historii: ${copy.history.length}'
              '${copy.clients.isEmpty ? '' : ', podopieczni: ${copy.clients.length}'}.'
              '${damaged == 0 ? '' : ' Pominięte uszkodzone wpisy: $damaged.'}',
          'Backup saved. Plans: ${copy.plans.length}, workouts in '
              'history: ${copy.history.length}'
              '${copy.clients.isEmpty ? '' : ', clients: ${copy.clients.length}'}.'
              '${damaged == 0 ? '' : ' Damaged entries skipped: $damaged.'}',
        ),
      );
    } on AppException catch (error) {
      _show(messenger, error.message);
    }
  }

  Future<void> _loadBackup(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final settings = SettingsScope.of(context);
    try {
      final bytes = await FilesScope.of(context)
          .open(title: tr('Wczytaj kopię', 'Load backup'));
      if (bytes == null) return;
      final stamp = clock.now().microsecondsSinceEpoch;
      final additions = await backup.additionsFrom(
        decodeBackup(bytes),
        newId: (index) => 'plan-$stamp-$index',
        sharing: settings.current.resultSharing,
      );
      if (additions.isEmpty) {
        return _show(
          messenger,
          tr(
            'Wszystko z tej kopii już jest w aplikacji.',
            'Everything from this backup is already in the app.',
          ),
        );
      }
      if (!context.mounted) return;
      final confirmed = await confirm(
        context,
        title: tr('Wczytać kopię?', 'Load the backup?'),
        message: tr(
          'Nowe plany: ${additions.plans.length}\n'
              'Nowe treningi w historii: ${additions.history.length}\n'
              '${additions.clients.isEmpty ? '' : 'Podopieczni z nowymi wynikami: ${additions.clients.length}\n'}'
              '\nTo, co już jest w aplikacji, się nie zmieni.',
          'New plans: ${additions.plans.length}\n'
              'New workouts in history: ${additions.history.length}\n'
              '${additions.clients.isEmpty ? '' : 'Clients with new results: ${additions.clients.length}\n'}'
              '\nWhat is already in the app will not change.',
        ),
        action: tr('Wczytaj', 'Load'),
        cancel: tr('Anuluj', 'Cancel'),
      );
      if (!confirmed) return;
      await backup.add(additions);
      var changed = settings.current;
      if (additions.sharing case final sharing?) {
        changed = changed.withResultSharing(sharing);
      }
      if (additions.clients.isNotEmpty) {
        changed = changed.withShowsClients(true);
      }
      await settings.change(changed);
      _show(messenger, tr('Wczytano kopię.', 'Backup loaded.'));
    } on AppException catch (error) {
      _show(messenger, error.message);
    }
  }

  static void _show(ScaffoldMessengerState messenger, String text) =>
      messenger.showSnackBar(SnackBar(content: Text(text)));

  Future<void> _change(BuildContext context, AppSettings settings) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await SettingsScope.of(context).change(settings);
    } on AppException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = SettingsScope.of(context).current;
    final shown = current.styleFor(
      systemIsDark: MediaQuery.platformBrightnessOf(context) == Brightness.dark,
    );
    void change(AppSettings settings) => _change(context, settings);
    return Scaffold(
      appBar: LargeTitleBar(title: tr('Ustawienia', 'Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 4, screenPadding, 24),
        children: [
          _SectionTitle(tr('Trening', 'Workout')),
          Card(
            child: SwitchListTile(
              contentPadding: const EdgeInsets.only(left: 18, right: 12),
              title: Text(tr('Ekran nie gaśnie', 'Keep screen on')),
              subtitle: TileDescription(
                tr(
                  'W trakcie treningu, także w przerwie. Dzięki temu telefon '
                      'da sygnał na koniec przerwy.$_browserSignalNote',
                  'During a workout, also while resting. This lets the phone '
                      'signal the end of the rest.$_browserSignalNote',
                ),
              ),
              value: current.keepScreenOn,
              onChanged: (keep) => change(current.withKeepScreenOn(keep)),
            ),
          ),
          _SectionTitle(tr('Asystent progresji', 'Progression assistant')),
          GroupedCard(
            children: [
              _switch(
                title: tr('Podpowiedź ciężaru', 'Weight suggestions'),
                subtitle: tr(
                  'Ciężar i cel powtórzeń na dziś z historii i szacunku 1RM, '
                      'mniej po przerwie. Wyłączona: ciężar z poprzedniego '
                      'razu, a skok tylko po wszystkich seriach na górze '
                      'zakresu.',
                  'Today’s weight and rep target from your history and '
                      'estimated 1RM, lower after a break. Off: the weight from '
                      'last time, and an increase only after every set hit the '
                      'top of the range.',
                ),
                value: current.suggestsWeights,
                onChanged: (value) =>
                    change(current.withSuggestsWeights(value)),
              ),
              _switch(
                title: tr(
                  'Korekta w trakcie treningu',
                  'Mid-workout adjustment',
                ),
                subtitle: tr(
                  'Po serii wyraźnie lżejszej albo cięższej niż w planie '
                      'przycisk z ciężarem na następną serię.',
                  'After a set clearly lighter or heavier than planned, a '
                      'button with the weight for the next set.',
                ),
                value: current.correctsSets,
                onChanged: (value) => change(current.withCorrectsSets(value)),
              ),
              _switch(
                title: tr('Sygnały po treningu', 'Post-workout signals'),
                subtitle: tr(
                  'Zastój, spadek, kalibracja RIR i powrót po przerwie na '
                      'podsumowaniu treningu'
                      '${current.showsClients ? ' i u podopiecznych' : ''}.',
                  'Plateau, decline, RIR calibration and return after a '
                      'break on the workout summary'
                      '${current.showsClients ? ' and for your clients' : ''}.',
                ),
                value: current.showsSignals,
                onChanged: (value) => change(current.withShowsSignals(value)),
              ),
              _LighterWeekTile(current: current, onChanged: change),
            ],
          ),
          _SectionTitle(tr('Szacunek 1RM', 'Estimated 1RM')),
          _EstimateSettings(current: current, onChanged: change),
          _SectionTitle(tr('Wytrzymałość', 'Endurance')),
          EnduranceSettings(current: current, onChanged: change),
          _SectionTitle(tr('Trener i podopieczni', 'Coach and clients')),
          GroupedCard(
            children: [
              ListTile(
                title: Text(tr('Podpis', 'Signature')),
                subtitle: TileDescription(
                  current.authorName.isEmpty
                      ? tr(
                          'Brak: nie widać, od kogo jest plan albo wyniki',
                          'None: plans and results do not show who they are '
                              'from',
                        )
                      : current.authorName,
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () async {
                  final name = await showAuthorDialog(
                    context,
                    initial: current.authorName,
                  );
                  if (name != null && context.mounted) {
                    await _change(context, current.withAuthorName(name));
                  }
                },
              ),
              _switch(
                title: tr('Zakładka Podopieczni', 'Clients tab'),
                subtitle: tr(
                  'Dla trenera: wyniki, które przysyłają podopieczni. Włącza '
                      'się sama po wklejeniu pierwszych.',
                  'For coaches: the results your clients send. Turns on by '
                      'itself after you paste the first ones.',
                ),
                value: current.showsClients,
                onChanged: (value) => change(current.withShowsClients(value)),
              ),
            ],
          ),
          _SectionTitle(tr('Kopia zapasowa', 'Backup')),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.save_alt_rounded),
                  title: Text(tr('Zapisz kopię', 'Save backup')),
                  subtitle: TileDescription(
                    tr(
                      current.showsClients
                          ? 'Plany, historia i podopieczni w jednym pliku'
                          : 'Plany i historia w jednym pliku',
                      current.showsClients
                          ? 'Plans, history and clients in one file'
                          : 'Plans and history in one file',
                    ),
                  ),
                  onTap: () => _saveBackup(context),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.restore_page_outlined),
                  title: Text(tr('Wczytaj kopię', 'Load backup')),
                  subtitle: TileDescription(
                    tr(
                      'Dodaje to, czego brakuje. Niczego nie usuwa.',
                      'Adds what is missing. Deletes nothing.',
                    ),
                  ),
                  onTap: () => _loadBackup(context),
                ),
              ],
            ),
          ),
          if (kIsWeb) const _BrowserDataNote(),
          _SectionTitle(tr('Język', 'Language')),
          _LanguageSettings(current: current, onChanged: change),
          _SectionTitle(tr('Wygląd', 'Appearance')),
          const _Sample(),
          _Subtitle(tr('Motyw', 'Theme')),
          Row(
            spacing: 8,
            children: [
              for (final style in AppStyle.values)
                Expanded(
                  child: _StyleTile(
                    style: style,
                    colors: buildColors(
                      style,
                      actions: current.actions,
                      timer: current.timer,
                    ),
                    isSelected: style == shown,
                    onTap: () => change(current.withStyle(style)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: SwitchListTile(
              contentPadding: const EdgeInsets.only(left: 18, right: 12),
              title: Text(tr('Dopasuj do systemu', 'Match system')),
              subtitle: TileDescription(
                tr(
                  'Jasny albo czarny, tak jak telefon',
                  'Light or black, like your phone',
                ),
              ),
              value: current.followsSystem,
              onChanged: (follows) =>
                  change(current.withStyle(follows ? null : shown)),
            ),
          ),
          _Subtitle(
            tr('Kolor główny', 'Main color'),
            tr('Przyciski, superserie, postęp', 'Buttons, supersets, progress'),
          ),
          _Palette(
            group: tr('Kolor główny', 'Main color'),
            selected: current.actions,
            isDark: shown.isDark,
            onSelected: (color) => change(current.withActions(color)),
          ),
          _Subtitle(
            tr('Kolor odliczania', 'Timer color'),
            tr('Przerwa, RIR, zapisane serie', 'Rest, RIR, saved sets'),
          ),
          _Palette(
            group: tr('Kolor odliczania', 'Timer color'),
            selected: current.timer,
            isDark: shown.isDark,
            onSelected: (color) => change(current.withTimer(color)),
          ),
          if (!current.hasDefaultAppearance)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: TextButton(
                onPressed: () => change(current.withDefaultAppearance()),
                child: Text(
                  tr('Przywróć domyślny wygląd', 'Restore default appearance'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Język aplikacji: z telefonu albo wybrany na stałe.
class _LanguageSettings extends StatelessWidget {
  const _LanguageSettings({required this.current, required this.onChanged});

  final AppSettings current;
  final ValueChanged<AppSettings> onChanged;

  @override
  Widget build(BuildContext context) => SegmentedPills(
    labels: [
      tr('Jak telefon', 'Same as phone'),
      for (final language in Language.values) language.label,
    ],
    selected: switch (current.language) {
      null => 0,
      final language => language.index + 1,
    },
    onSelected: (index) => onChanged(
      current.withLanguage(index == 0 ? null : Language.values[index - 1]),
    ),
  );
}

/// Wybór modelu 1RM i poprawki RIR.
class _EstimateSettings extends StatelessWidget {
  const _EstimateSettings({required this.current, required this.onChanged});

  final AppSettings current;
  final ValueChanged<AppSettings> onChanged;

  static String _describe(EstimateMethod method) => switch (method) {
    EstimateMethod.classic => tr(
      'Wzór Epleya z wpisanym RIR, z najlepszej serii treningu.',
      'Epley formula with the RIR you enter, from the best set '
          'of the workout.',
    ),
    EstimateMethod.experimental => tr(
      'Osobista krzywa dla każdego ćwiczenia i siła śledzona w czasie, '
          'zawsze z przedziałem.',
      'A personal curve for each exercise and strength tracked '
          'over time, always with a range.',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final correction = current.reserveCorrection;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                SegmentedPills(
                  labels: [
                    for (final method in EstimateMethod.values) method.label,
                  ],
                  selected: current.estimateMethod.index,
                  onSelected: (index) => onChanged(
                    current.withEstimateMethod(EstimateMethod.values[index]),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(_describe(current.estimateMethod), style: muted),
                ),
              ],
            ),
          ),
        ),
        if (current.estimateMethod == EstimateMethod.experimental)
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 12, 14),
              child: Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: TileDescription.gap,
                      children: [
                        Text(
                          tr('Poprawka RIR', 'RIR adjustment'),
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          tr(
                            'Ludzie zwykle mają w zapasie ok. 1 powtórzenie '
                                'więcej, niż oceniają. Tyle model dolicza do '
                                'wpisanego RIR.',
                            'People usually have about 1 more rep in reserve than they '
                                'think. The model adds this much to the RIR you enter.',
                          ),
                          style: muted,
                        ),
                      ],
                    ),
                  ),
                  ValueStepper(
                    value: correction == 0
                        ? '0'
                        : '+${formatWeight(correction)}',
                    semanticsLabel: tr(
                      'Poprawka ${formatWeight(correction)} powtórzenia',
                      'Adjustment of ${formatWeight(correction)} reps',
                    ),
                    lessTooltip: tr('Mniejsza poprawka', 'Smaller adjustment'),
                    moreTooltip: tr('Większa poprawka', 'Larger adjustment'),
                    onLess: correction > 0
                        ? () => onChanged(
                            current.withReserveCorrection(
                              correction - AppSettings.reserveCorrectionStep,
                            ),
                          )
                        : null,
                    onMore: correction < AppSettings.maxReserveCorrection
                        ? () => onChanged(
                            current.withReserveCorrection(
                              correction + AppSettings.reserveCorrectionStep,
                            ),
                          )
                        : null,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Nagłówek działu ustawień.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 26, 4, 12),
    child: Semantics(
      header: true,
      child: Text(title, style: Theme.of(context).textTheme.headlineSmall),
    ),
  );
}

/// Safari nie wibruje, a wyciszony iPhone nie gra dźwięków ze stron.
String get _browserSignalNote => kIsWeb
    ? tr(
        ' Na iPhonie tylko dźwięk, gdy telefon nie jest wyciszony.',
        ' On an iPhone only sound, when the phone is not muted.',
      )
    : '';

/// W przeglądarce kopia to jedyna droga, żeby dane nie przepadły.
class _BrowserDataNote extends StatelessWidget {
  const _BrowserDataNote();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
      child: Text(
        tr(
          'Plany i historia są tylko w tej przeglądarce, na tym urządzeniu. '
              'Zapisz kopię, zanim wyczyścisz dane Safari albo zmienisz telefon. '
              'Kopię wczytasz też w aplikacji na Androida, i odwrotnie.',
          'Your plans and history exist only in this browser, on '
              'this device. Save a backup before you clear Safari data '
              'or change phones. You can also load it in the Android '
              'app, and the other way round.',
        ),
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Nagłówek części działu, z opcjonalnym opisem.
class _Subtitle extends StatelessWidget {
  const _Subtitle(this.title, [this.description]);

  final String title;
  final String? description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TileDescription.gap,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          if (description case final description?)
            Text(
              description,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}

/// Wycinek treningu, na którym od razu widać wybrane kolory.
class _Sample extends StatelessWidget {
  const _Sample();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final styles = theme.textTheme;
    return ExcludeSemantics(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            spacing: 18,
            children: [
              CountdownRing(
                fractionLeft: 0.7,
                size: 96,
                child: Text('1:24', style: styles.titleLarge),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Shoulder Superset',
                      style: styles.titleSmall?.copyWith(
                        color: colors.tertiary,
                      ),
                    ),
                    Text('Cable Lateral Raise', style: styles.titleMedium),
                    const SizedBox(height: 10),
                    Container(
                      height: 40,
                      alignment: Alignment.center,
                      decoration: ShapeDecoration(
                        color: colors.primary,
                        shape: const StadiumBorder(),
                      ),
                      child: Text(
                        tr('Zapisz serię', 'Save set'),
                        style: styles.titleSmall?.copyWith(
                          color: colors.onPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Motyw jako miniatura ekranu w jego kolorach.
class _StyleTile extends StatelessWidget {
  const _StyleTile({
    required this.style,
    required this.colors,
    required this.isSelected,
    required this.onTap,
  });

  final AppStyle style;
  final ColorScheme colors;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      selected: isSelected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(fieldRadius),
        child: Column(
          spacing: 6,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 116,
              padding: const EdgeInsets.fromLTRB(9, 12, 9, 9),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(fieldRadius),
                border: Border.all(
                  color: isSelected
                      ? theme.colorScheme.onSurface
                      : theme.colorScheme.outlineVariant,
                  width: isSelected ? 3 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _bar(colors.onSurface, width: 34, height: 7),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 5,
                      children: [
                        _bar(colors.onSurface, width: 26, height: 4),
                        _bar(colors.onSurfaceVariant, width: 18, height: 4),
                        _bar(colors.secondary, width: 12, height: 12),
                      ],
                    ),
                  ),
                  const Spacer(),
                  _bar(colors.primary, width: double.infinity, height: 13),
                ],
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                style.label,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _bar(
    Color color, {
    required double width,
    required double height,
  }) => Container(
    width: width,
    height: height,
    decoration: ShapeDecoration(color: color, shape: const StadiumBorder()),
  );
}

/// Paleta kolorów, po sześć w rzędzie.
class _Palette extends StatelessWidget {
  const _Palette({
    required this.group,
    required this.selected,
    required this.isDark,
    required this.onSelected,
  });

  final String group;
  final AccentColor selected;
  final bool isDark;
  final ValueChanged<AccentColor> onSelected;

  static const _perRow = 6;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: Column(
          spacing: 6,
          children: [
            for (
              var start = 0;
              start < AccentColor.values.length;
              start += _perRow
            )
              Row(
                children: [
                  for (final color
                      in AccentColor.values.skip(start).take(_perRow))
                    Expanded(child: Center(child: _swatch(context, color))),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _swatch(BuildContext context, AccentColor color) {
    final fill = accentShade(color, isDark: isDark);
    final isSelected = color == selected;
    return Tooltip(
      message: '$group: ${color.label}',
      child: Semantics(
        button: true,
        selected: isSelected,
        child: InkResponse(
          onTap: () => onSelected(color),
          radius: 26,
          child: Container(
            width: 46,
            height: 46,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                width: 2.5,
                color: isSelected ? fill : Colors.transparent,
              ),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
              child: isSelected
                  ? Icon(Icons.check_rounded, size: 20, color: inkOn(fill))
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

SwitchListTile _switch({
  required String title,
  required String subtitle,
  required bool value,
  required ValueChanged<bool>? onChanged,
}) => SwitchListTile(
  contentPadding: const EdgeInsets.only(left: 18, right: 12),
  title: Text(title),
  subtitle: TileDescription(subtitle),
  value: value,
  onChanged: onChanged,
);

/// Ręczne włączenie i wyłączenie lżejszego tygodnia.
class _LighterWeekTile extends StatelessWidget {
  const _LighterWeekTile({required this.current, required this.onChanged});

  final AppSettings current;
  final ValueChanged<AppSettings> onChanged;

  @override
  Widget build(BuildContext context) {
    final now = clock.now();
    final isOn = current.isLighterWeek(now);
    return ListTile(
      contentPadding: const EdgeInsets.only(left: 18, right: 12),
      title: Text(tr('Lżejszy tydzień', 'Deload week')),
      subtitle: TileDescription(
        isOn
            ? tr(
                'Trwa do ${formatShortDate(current.lighterWeekUntil!)}. '
                    'Mniej serii, RIR o 2 wyżej, bez ćwiczeń izolowanych.',
                'Until ${formatShortDate(current.lighterWeekUntil!)}. '
                    'Fewer sets, RIR 2 higher, no isolation exercises.',
              )
            : tr(
                'Na 7 dni: serie mniej więcej o połowę, RIR o 2 wyżej, '
                    'bez ćwiczeń izolowanych. Plany od trenera bez zmian.',
                'For 7 days: about half the sets, RIR 2 higher, no '
                    'isolation exercises. Plans from a coach stay unchanged.',
              ),
      ),
      trailing: TextButton(
        onPressed: () =>
            onChanged(current.withLighterWeekFrom(isOn ? null : now)),
        child: Text(isOn ? tr('Zakończ', 'End') : tr('Zacznij', 'Start')),
      ),
    );
  }
}
