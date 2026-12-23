import 'package:material_ui/material_ui.dart';

import '../../data/fit_reader.dart';
import '../../domain/language.dart';
import '../../domain/recording/recording.dart';
import '../file_exchange.dart';
import '../formatting.dart';

/// Trening z pliku, który wskaże użytkownik; `null`, gdy zrezygnuje. Rzuca
/// `AppException`, gdy pliku nie da się odczytać.
///
/// Czytanie zajmuje całą klatkę, więc [onReading] najpierw pozwala pokazać
/// kółko.
Future<Recording?> pickRecording(
  BuildContext context, {
  required ValueChanged<bool> onReading,
}) async {
  final bytes = await FilesScope.of(context)
      .open(title: tr('Wybierz plik .fit', 'Choose a .fit file'));
  if (bytes == null) return null;
  onReading(true);
  final List<Recording> recordings;
  try {
    await WidgetsBinding.instance.endOfFrame;
    recordings = readRecordings(bytes);
  } finally {
    onReading(false);
  }
  if (recordings.length == 1) return recordings.single;
  return context.mounted ? _chooseFrom(context, recordings) : null;
}

/// Plik z kilkoma dyscyplinami, np. z triathlonu.
Future<Recording?> _chooseFrom(
  BuildContext context,
  List<Recording> recordings,
) => showDialog<Recording>(
  context: context,
  builder: (context) => SimpleDialog(
    title: Text(
      tr(
        'W pliku jest kilka treningów',
        'There are several workouts in the file',
      ),
    ),
    children: [
      for (final recording in recordings)
        SimpleDialogOption(
          onPressed: () => Navigator.of(context).pop(recording),
          child: Text(
            '${recording.activity.label} · ${formatClock(recording.length)}',
          ),
        ),
    ],
  ),
);
