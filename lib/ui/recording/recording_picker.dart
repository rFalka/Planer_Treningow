import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../data/fit_reader.dart';
import '../../domain/errors.dart';
import '../../domain/language.dart';
import '../../domain/recording/recording.dart';
import '../file_exchange.dart';
import '../formatting.dart';
import 'recording_choice_screen.dart';

/// Trening z pliku, który wskaże użytkownik; `null`, gdy zrezygnuje. Rzuca
/// [AppException], gdy pliku nie da się odczytać.
Future<Recording?> pickRecording(
  BuildContext context, {
  required ValueChanged<bool> onReading,
}) async {
  final bytes = await FilesScope.of(context).open(title: _title);
  if (bytes == null) return null;
  final recordings = await _read([bytes], onReading: onReading);
  if (recordings.length == 1) return recordings.single;
  return context.mounted ? _chooseFrom(context, recordings) : null;
}

/// Jeden albo kilka treningów od najnowszego, także z archiwum ze wszystkimi
/// naraz; pusta lista, gdy użytkownik zrezygnuje. Rzuca [AppException], gdy
/// niczego nie da się odczytać.
///
/// Gdy treningów jest więcej, pyta, które wziąć, i zaznacza podobne do [like].
Future<List<Recording>> pickRecordings(
  BuildContext context, {
  required ValueChanged<bool> onReading,
  Recording? like,
}) async {
  final files = await FilesScope.of(context).openAll(title: _title);
  if (files.isEmpty) return const [];
  final recordings = await _read(files, onReading: onReading);
  if (recordings.length == 1) return recordings;
  final others = [
    for (final recording in recordings)
      if (like == null || !like.hasDate || recording.start != like.start)
        recording,
  ];
  if (others.length < 2) return others;
  if (!context.mounted) return const [];
  final chosen = await Navigator.of(context)
      .push(RecordingChoiceScreen.route(others, like: like));
  return chosen ?? const [];
}

String get _title => tr('Wybierz plik .fit', 'Choose a .fit file');

/// Czyta [files] po kolei. Każdy trening zajmuje całą klatkę, więc
/// [onReading] najpierw pozwala pokazać kółko, a między treningami ekran się
/// odświeża.
Future<List<Recording>> _read(
  List<Uint8List> files, {
  required ValueChanged<bool> onReading,
}) async {
  onReading(true);
  final recordings = <Recording>[];
  AppException? problem;
  try {
    for (final bytes in files) {
      await WidgetsBinding.instance.endOfFrame;
      try {
        for (final recording in readAllRecordings(bytes)) {
          recordings.add(recording);
          await WidgetsBinding.instance.endOfFrame;
        }
      } on AppException catch (error) {
        problem ??= error;
      }
    }
  } finally {
    onReading(false);
  }
  if (recordings.isEmpty) throw problem!;
  return recordings;
}

/// Plik z kilkoma treningami, z których potrzebny jest jeden.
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
