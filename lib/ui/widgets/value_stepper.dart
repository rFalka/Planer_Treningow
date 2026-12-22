import 'package:material_ui/material_ui.dart';

import 'circle_button.dart';

/// Wartość między przyciskami − i +, bez wpisywania z klawiatury.
class ValueStepper extends StatelessWidget {
  const ValueStepper({
    super.key,
    required this.value,
    required this.semanticsLabel,
    required this.lessTooltip,
    required this.moreTooltip,
    required this.onLess,
    required this.onMore,
    this.background,
  });

  final String value;

  /// Wartość z nazwą, dla czytnika ekranu.
  final String semanticsLabel;
  final String lessTooltip;
  final String moreTooltip;

  /// `null`, gdy wartość jest już najmniejsza.
  final VoidCallback? onLess;

  /// `null`, gdy wartość jest już największa.
  final VoidCallback? onMore;
  final Color? background;

  static const _buttonSize = 40.0;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 8,
    children: [
      CircleButton(
        icon: Icons.remove_rounded,
        tooltip: lessTooltip,
        size: _buttonSize,
        background: background,
        onPressed: onLess,
      ),
      SizedBox(
        width: 46,
        child: Text(
          value,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
          semanticsLabel: semanticsLabel,
        ),
      ),
      CircleButton(
        icon: Icons.add_rounded,
        tooltip: moreTooltip,
        size: _buttonSize,
        background: background,
        onPressed: onMore,
      ),
    ],
  );
}
