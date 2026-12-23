import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'circle_button.dart';

/// Pasek z dużym tytułem pod przyciskami, jak w aplikacjach na iPhonie.
class LargeTitleBar extends StatelessWidget implements PreferredSizeWidget {
  const LargeTitleBar({
    super.key,
    required this.title,
    this.actions = const [],
    this.canGoBack = true,
    this.bottom,
  });

  final String title;

  /// Przyciski z prawej strony; na ekranie głównym stoją obok tytułu.
  final List<Widget> actions;
  final bool canGoBack;

  /// Dodatkowy wiersz pod tytułem, np. zakładki.
  final PreferredSizeWidget? bottom;

  static const _toolbarHeight = 60.0;
  static const _titleHeight = 52.0;

  @override
  Size get preferredSize => Size.fromHeight(
    (canGoBack ? _toolbarHeight : 0) +
        _titleHeight +
        _topPadding +
        (bottom?.preferredSize.height ?? 0),
  );

  double get _topPadding => canGoBack ? 0 : 20;

  @override
  Widget build(BuildContext context) {
    return AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: canGoBack ? _toolbarHeight : 0,
      leadingWidth: screenPadding + 44,
      leading: canGoBack
          ? const Padding(
              padding: EdgeInsets.only(left: screenPadding),
              child: Center(child: CircleBackButton()),
            )
          : null,
      actions: canGoBack
          ? [...actions, const SizedBox(width: screenPadding)]
          : null,
      bottom: PreferredSize(
        preferredSize: Size.fromHeight(
          preferredSize.height - (canGoBack ? _toolbarHeight : 0),
        ),
        child: Column(
          children: [
            SizedBox(height: _topPadding),
            SizedBox(
              height: _titleHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: screenPadding),
                child: Row(
                  spacing: 10,
                  children: [
                    Expanded(child: _Title(title)),
                    if (!canGoBack) ...actions,
                  ],
                ),
              ),
            ),
            ?bottom,
          ],
        ),
      ),
    );
  }
}

/// Drobny podpis pod tytułem, np. „Tygodnie 1–4”.
class TitleCaption extends StatelessWidget implements PreferredSizeWidget {
  const TitleCaption(this.text, {super.key});

  final String text;

  @override
  Size get preferredSize => const Size.fromHeight(30);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: preferredSize.height,
      alignment: Alignment.topLeft,
      padding: const EdgeInsets.symmetric(horizontal: screenPadding + 2),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Okrągła strzałka powrotu.
class CircleBackButton extends StatelessWidget {
  const CircleBackButton({super.key});

  @override
  Widget build(BuildContext context) => CircleButton(
    icon: Icons.chevron_left,
    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
    onPressed: () => Navigator.of(context).maybePop(),
  );
}

/// Tytuł w jednym wierszu. Długa nazwa dostaje mniejszy krój, a bardzo długa
/// kończy się wielokropkiem.
class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final styles = Theme.of(context).textTheme;
    return Semantics(
      header: true,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
        style: switch (text.length) {
          <= 18 => styles.headlineLarge,
          <= 26 => styles.headlineSmall,
          _ => styles.titleLarge,
        },
      ),
    );
  }
}
