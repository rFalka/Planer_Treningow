import 'package:material_ui/material_ui.dart';

/// Ekran z własnym miejscem na komunikat „Usunięto… Cofnij”.
///
/// Własny `ScaffoldMessenger` sprawia, że komunikat znika razem z ekranem.
/// Wspólny zostałby na wierzchu i cofał zmiany w ekranie, którego już nie ma.
mixin UndoMessenger<T extends StatefulWidget> on State<T> {
  final _messenger = GlobalKey<ScaffoldMessengerState>();

  Widget withMessenger(Widget scaffold) =>
      ScaffoldMessenger(key: _messenger, child: scaffold);

  void showMessage(String text, {String? action, VoidCallback? onAction}) {
    hideMessage();
    _messenger.currentState?.showSnackBar(
      SnackBar(
        content: Text(text),
        duration: const Duration(seconds: 6),
        persist: false,
        action: action == null || onAction == null
            ? null
            : SnackBarAction(label: action, onPressed: onAction),
      ),
    );
  }

  /// Po następnej zmianie cofnięcie zgubiłoby ją, więc komunikat znika.
  void hideMessage() => _messenger.currentState?.clearSnackBars();
}
