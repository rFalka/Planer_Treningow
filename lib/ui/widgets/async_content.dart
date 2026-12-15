import 'package:material_ui/material_ui.dart';

import '../../domain/errors.dart';

/// Pokazuje dane wczytywane w tle: kółko postępu, treść albo komunikat
/// o błędzie z możliwością ponowienia.
class AsyncContent<T> extends StatefulWidget {
  const AsyncContent({super.key, required this.load, required this.builder});

  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data) builder;

  @override
  State<AsyncContent<T>> createState() => _AsyncContentState<T>();
}

class _AsyncContentState<T> extends State<AsyncContent<T>> {
  late Future<T> _future = widget.load();

  void _retry() => setState(() {
    _future = widget.load();
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final error = snapshot.error;
        if (error != null) {
          return ErrorMessage(error: error, onRetry: _retry);
        }
        return widget.builder(context, snapshot.data as T);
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
      _ => 'Nieoczekiwany błąd: $error',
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
              child: const Text('Spróbuj ponownie'),
            ),
          ],
        ),
      ),
    );
  }
}
