import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../editor/plan_field.dart';
import '../theme.dart';
import '../widgets/number_field.dart';

/// Czy wiersz szeroki na [width] jest za wąski, żeby podpis stał obok dwóch
/// komórek. Zależy też od wielkości tekstu ustawionej w telefonie.
bool isNarrowRow(BuildContext context, double width) =>
    width < 280 * MediaQuery.textScalerOf(context).scale(14) / 14;

/// Komórka na liczbę w wierszu kreatora.
///
/// Dotknięcie otwiera ją do pisania i zaznacza całą liczbę. Dopóki się w niej
/// nie pisze, nie reaguje na przytrzymanie, bo ono przesuwa cały wiersz.
class ValueCell extends StatefulWidget {
  const ValueCell({
    super.key,
    required this.label,
    required this.text,
    required this.onChanged,
    required this.check,
    this.onLeft,
    this.hint,
    this.suffix,
    this.isDecimal = false,
    this.isRange = false,
    this.isFollowed = false,
    this.autofocus = false,
  });

  /// Nazwa komórki dla czytnika ekranu.
  final String label;
  final String text;
  final ValueChanged<String> onChanged;

  /// Zgłasza błąd, gdy wartości nie da się odczytać. Komunikat pojawia się
  /// pod komórką po wyjściu z niej, a przy pustej dopiero po zapisaniu.
  final void Function(String text) check;

  /// Wywoływane po wyjściu z komórki, np. żeby uporządkować zapis.
  final VoidCallback? onLeft;
  final String? hint;

  /// Miejsce za liczbą, np. na jednostkę.
  final Widget? suffix;

  /// Czy oprócz cyfr można wpisać przecinek i dwukropek.
  final bool isDecimal;

  /// Czy można wpisać zakres, np. „6-8”. Klawiatura z cyframi nie ma w iPhonie
  /// kreski, dlatego zastępuje ją przecinek.
  final bool isRange;

  /// Czy zaraz za nią jest następna komórka do pisania. Klawiatura przenosi
  /// wtedy do niej, zamiast się schować.
  final bool isFollowed;

  /// Czy od razu otwiera się do pisania, np. w dopiero dodanym wierszu.
  final bool autofocus;

  static const height = 50.0;

  /// Nad klawiaturą ma być widać także przycisk pod wierszem.
  static const _scrollPadding = EdgeInsets.fromLTRB(20, 20, 20, 84);

  @override
  State<ValueCell> createState() => _ValueCellState();
}

class _ValueCellState extends State<ValueCell> {
  final _field = GlobalKey<FormFieldState<String>>();
  late final _text = TextEditingController(text: widget.text);
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_focusChanged);
    if (!widget.autofocus) return;
    // Zwykły „autofocus” nie działa, gdy pisało się przed chwilą w innym polu.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  /// Tekst może się zmienić także z zewnątrz, np. po wybraniu innego
  /// tygodnia.
  @override
  void didUpdateWidget(ValueCell old) {
    super.didUpdateWidget(old);
    if (widget.text != _text.text) _text.text = widget.text;
    if (_field.currentState?.hasError ?? false) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _field.currentState?.validate();
      });
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  void _focusChanged() {
    if (_focus.hasFocus) {
      selectAll(_text);
    } else {
      widget.onLeft?.call();
      if (_text.text.trim().isNotEmpty) _field.currentState?.validate();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => FormField<String>(
    key: _field,
    validator: (_) => messageFrom(widget.check, _text.text),
    builder: (field) {
      final theme = Theme.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _box(theme.colorScheme, hasError: field.hasError),
          if (field.errorText case final error?)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
              child: Text(
                error,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
        ],
      );
    },
  );

  Widget _box(ColorScheme colors, {required bool hasError}) {
    final isActive = _focus.hasFocus;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: isActive ? null : _focus.requestFocus,
      child: Container(
        constraints: const BoxConstraints(minHeight: ValueCell.height),
        // Ramka leży na tle, więc jej pojawienie się nie przesuwa liczby.
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(fieldRadius),
          border: hasError || isActive
              ? Border.all(
                  color: hasError ? colors.error : colors.secondary,
                  width: 2,
                )
              : null,
        ),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(fieldRadius),
        ),
        child: Row(
          children: [
            Expanded(
              child: AbsorbPointer(absorbing: !isActive, child: _input()),
            ),
            ?widget.suffix,
          ],
        ),
      ),
    );
  }

  Widget _input() => Semantics(
    label: widget.label,
    child: TextField(
      controller: _text,
      focusNode: _focus,
      onChanged: widget.onChanged,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.titleMedium,
      keyboardType: TextInputType.numberWithOptions(
        decimal: widget.isDecimal || widget.isRange,
      ),
      textInputAction: widget.isFollowed ? TextInputAction.next : null,
      scrollPadding: ValueCell._scrollPadding,
      inputFormatters: widget.isRange
          ? [
              FilteringTextInputFormatter(
                RegExp('[^0-9-]+'),
                allow: false,
                replacementString: '-',
              ),
            ]
          : [
              FilteringTextInputFormatter.allow(
                widget.isDecimal ? RegExp('[0-9.,:]') : RegExp('[0-9]'),
              ),
            ],
      decoration: InputDecoration(
        hintText: widget.hint,
        filled: false,
        isDense: true,
        contentPadding: const EdgeInsets.fromLTRB(8, 12, 4, 12),
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
      ),
    ),
  );
}
