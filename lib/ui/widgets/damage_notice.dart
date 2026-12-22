import 'package:material_ui/material_ui.dart';

import '../../data/json_store.dart';
import '../../domain/errors.dart';
import '../../domain/language.dart';
import 'confirm_dialog.dart';
import 'lighter_week_note.dart';

/// Informacja o zapisanych wpisach, których nie da się odczytać. Bez
/// uszkodzonych wpisów nic nie zajmuje.
///
/// Lista obok pokazuje pozostałe, więc bez tej karty użytkownik nie
/// wiedziałby, że czegoś brakuje. Usuwa je dopiero na jego życzenie.
class DamageNotice extends StatefulWidget {
  const DamageNotice({super.key, required this.source, required this.describe});

  final DamageReport source;

  /// Opis z liczbą, np. „1 plan”.
  final String Function(int count) describe;

  @override
  State<DamageNotice> createState() => _DamageNoticeState();
}

class _DamageNoticeState extends State<DamageNotice> {
  List<DamagedEntry> _damaged = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final damaged = await widget.source.loadDamaged();
      if (mounted) setState(() => _damaged = damaged);
    } on AppException {
      // Gdy nie da się odczytać niczego, mówi o tym lista obok.
    }
  }

  Future<void> _delete() async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await confirm(
      context,
      title: tr('Usunąć uszkodzone dane?', 'Delete the damaged data?'),
      message: tr(
        'Tych danych nie da się odczytać: '
            '${widget.describe(_damaged.length)}. Jeśli masz kopię zapasową, '
            'możesz je z niej przywrócić w ustawieniach.',
        'This data cannot be read: '
            '${widget.describe(_damaged.length)}. If you have a '
            'backup, you can restore it in the settings.',
      ),
      action: tr('Usuń', 'Delete'),
      cancel: tr('Anuluj', 'Cancel'),
    );
    if (!confirmed) return;
    try {
      for (final entry in _damaged) {
        await widget.source.deleteDamaged(entry);
      }
    } on AppException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => _damaged.isEmpty
      ? const SizedBox.shrink()
      : InfoNote(
          icon: Icons.warning_amber_rounded,
          title: tr('Uszkodzone dane', 'Damaged data'),
          text: tr(
            'Nie da się odczytać: ${widget.describe(_damaged.length)}. '
                'Reszta działa normalnie.',
            'Cannot read: ${widget.describe(_damaged.length)}. '
                'Everything else works normally.',
          ),
          action: TextButton(
            onPressed: _delete,
            child: Text(tr('Usuń', 'Delete')),
          ),
        );
}
