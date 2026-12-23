import 'package:material_ui/material_ui.dart';

import '../../domain/errors.dart';
import '../../domain/language.dart';

/// Pokazuje dane wczytywane w tle: kółko postępu, treść albo komunikat
/// o błędzie z możliwością ponowienia.
class AsyncContent<T extends Object> extends StatefulWidget {
  const AsyncContent({
    super.key,
    required this.load,
    required this.builder,
    this.version = 0,
    this.frame,
  });

  final Future<T> Function() load;

  /// Zmiana numeru wczytuje dane od nowa. Do tego czasu zostaje poprzednia
  /// treść: kółko w jej miejscu skróciłoby listę i przewinęło ją na górę.
  final int version;
  final Widget Function(BuildContext context, T data) builder;

  /// Otacza kółko i komunikat o błędzie, gdy [builder] buduje cały ekran
  /// z własnym paskiem.
  final Widget Function(Widget status)? frame;

  @override
  State<AsyncContent<T>> createState() => _AsyncContentState<T>();
}

class _AsyncContentState<T extends Object> extends State<AsyncContent<T>> {
  late Future<T> _future = widget.load();

  @override
  void didUpdateWidget(AsyncContent<T> old) {
    super.didUpdateWidget(old);
    if (widget.version != old.version) _future = widget.load();
  }

  void _retry() => setState(() {
    _future = widget.load();
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: _future,
      builder: (context, snapshot) {
        // Przy ponownym wczytywaniu [snapshot] trzyma jeszcze stare dane.
        if (snapshot.data case final data?) {
          return widget.builder(context, data);
        }
        final status = snapshot.connectionState != ConnectionState.done
            ? const Center(child: CircularProgressIndicator())
            : ErrorMessage(
                error: snapshot.error ?? tr('brak danych', 'no data'),
                onRetry: _retry,
              );
        return widget.frame?.call(status) ?? status;
      },
    );
  }
}

/// Komunikat o błędzie z przyciskiem ponowienia.
class ErrorMessage extends StatelessWidget {
  const ErrorMessage({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final message = switch (error) {
      AppException(:final message) => message,
      _ => tr('Nieoczekiwany błąd: $error', 'Unexpected error: $error'),
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            Icon(
              Icons.error_outline,
              size: 40,
              color: Theme.of(context).colorScheme.error,
            ),
            Text(message, textAlign: TextAlign.center),
            FilledButton(
              onPressed: onRetry,
              child: Text(tr('Spróbuj ponownie', 'Try again')),
            ),
          ],
        ),
      ),
    );
  }
}
