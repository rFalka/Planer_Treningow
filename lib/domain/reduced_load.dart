import 'dart:math' as math;

import 'formatting.dart';

/// Ciężar lżejszy od [kilograms] o ułamek [fraction], zaokrąglony do skoku
/// [stepKg], ale zawsze co najmniej o jeden skok niższy.
///
/// W ćwiczeniu z masą ciała [bodyKg] ułamek liczy się od całości, a wynikiem
/// jest samo obciążenie, najmniej 0.
double reducedLoad(
  double kilograms,
  double fraction, {
  required double stepKg,
  double bodyKg = 0,
}) {
  final exact = (kilograms + bodyKg) * (1 - fraction) - bodyKg;
  final rounded = (exact / stepKg).round() * stepKg;
  return roundWeight(math.max(0, math.min(rounded, kilograms - stepKg)));
}
