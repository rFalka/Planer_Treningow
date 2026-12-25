import 'package:material_ui/material_ui.dart';

/// Zebrane powtórzenia: odcinek na serię, a na końcu to, co zostało do sumy.
class RepTotalBar extends StatelessWidget {
  const RepTotalBar({super.key, required this.done, required this.total});

  /// Powtórzenia kolejnych serii.
  final List<int> done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final left = total - done.fold<int>(0, (sum, reps) => sum + reps);
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: SizedBox(
          height: 8,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 3,
            children: [
              for (final (reps, color) in [
                for (final reps in done) (reps, colors.secondary),
                (left, colors.surfaceContainerHighest),
              ])
                if (reps > 0)
                  Expanded(
                    flex: reps,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
