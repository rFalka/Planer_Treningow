import 'package:material_ui/material_ui.dart';

/// Zaokrąglone pole bez ramki, z podpisem w środku.
///
/// [OutlineInputBorder] kładzie podpis na krawędzi, a bez widocznej ramki
/// wyglądałoby to na przypadkowe przesunięcie. Ramka pojawia się tylko, gdy
/// pole jest aktywne albo ma błąd.
class FilledInputBorder extends OutlineInputBorder {
  const FilledInputBorder({super.borderSide, super.borderRadius});

  FilledInputBorder._from(OutlineInputBorder other)
    : super(borderSide: other.borderSide, borderRadius: other.borderRadius);

  @override
  bool get isOutline => false;

  @override
  FilledInputBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
  }) => FilledInputBorder(
    borderSide: borderSide ?? this.borderSide,
    borderRadius: borderRadius ?? this.borderRadius,
  );

  @override
  FilledInputBorder scale(double t) => ._from(super.scale(t));

  /// Podpis jest w środku, więc ramka nie potrzebuje na niego przerwy.
  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0,
    double gapPercentage = 0,
    TextDirection? textDirection,
  }) => super.paint(canvas, rect, textDirection: textDirection);

  // Klasa bazowa zwraca zwykłą ramkę, przez co podpis skakałby w trakcie
  // animacji.
  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) =>
      _keepType(super.lerpFrom(a, t));

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) =>
      _keepType(super.lerpTo(b, t));

  static ShapeBorder? _keepType(ShapeBorder? border) =>
      border is OutlineInputBorder ? FilledInputBorder._from(border) : border;
}
