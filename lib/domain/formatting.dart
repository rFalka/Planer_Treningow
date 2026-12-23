import 'language.dart';

/// Czas opisowo: „45 s”, „6 min”, „1 min 30 s”.
String formatDuration(Duration duration) {
  final minutes = duration.inMinutes;
  final seconds = duration.inSeconds % 60;
  return [
    if (minutes > 0) '$minutes min',
    if (seconds > 0 || minutes == 0) '$seconds s',
  ].join(' ');
}

/// Ciężar bez ogona, który zostaje po rachunkach na ułamkach dziesiętnych:
/// 3 × 0,1 to 0,3, a nie 0,30000000000000004. Zostawia gramy.
double roundWeight(double kilograms) =>
    kilograms.abs() < 1e9 ? (kilograms * 1000).round() / 1000 : kilograms;

/// Ułamek jako procent z najwyżej jednym miejscem po przecinku: 0,125 to
/// „12,5”.
String formatPercent(double fraction) =>
    formatWeight((fraction * 1000).round() / 10);

/// Znak przed ułamkiem: „62,5” po polsku, „62.5” po angielsku.
String get decimalSeparator => tr(',', '.');

/// Powtórzenia, np. „8 powt.”; [reps] to liczba albo zakres.
String formatReps(Object reps) =>
    tr('$reps powt.', '$reps' == '1' ? '1 rep' : '$reps reps');

/// Ciężar bez zbędnego zera: „60”, „62,5”.
String formatWeight(double kilograms) {
  final rounded = roundWeight(kilograms);
  final text = rounded == rounded.roundToDouble()
      ? rounded.toStringAsFixed(0)
      : rounded.toString();
  return text.replaceFirst('.', decimalSeparator);
}

/// Ciężar wyliczony, zaokrąglony do 0,5 kg, np. szacowany 1RM: „116,5”.
String formatEstimatedWeight(double kilograms) =>
    formatWeight((kilograms * 2).round() / 2);

/// Obciążenie ze znakiem, zaokrąglone do 0,5 kg: „+22,5 kg”, „−5 kg”, „0 kg”.
String formatSignedWeight(double kilograms) {
  final rounded = (kilograms * 2).round() / 2;
  final sign = rounded > 0
      ? '+'
      : rounded < 0
      ? '−'
      : '';
  return '$sign${formatWeight(rounded.abs())} kg';
}

/// Liczba z rzeczownikiem w dobrej formie, np. „1 trening”, „3 treningi”,
/// „5 treningów”. Po angielsku [few] i [many] są takie same.
String countOf(int count, String one, String few, String many) {
  final tens = count % 100;
  final units = count % 10;
  final word = count == 1
      ? one
      : units >= 2 && units <= 4 && (tens < 12 || tens > 14)
      ? few
      : many;
  return '$count $word';
}

/// Liczba tygodni, np. „10 tygodni”.
String formatWeekCount(int weeks) => countOf(
  weeks,
  tr('tydzień', 'week'),
  tr('tygodnie', 'weeks'),
  tr('tygodni', 'weeks'),
);

/// RIR/SIR kolejnych serii jak w planie, np. „2-2-A”; [amrapSets] to pozycje
/// serii do upadku.
String formatReserve(List<int> targets, Set<int> amrapSets) => [
  for (final (position, reserve) in targets.indexed)
    amrapSets.contains(position) ? 'A' : '$reserve',
].join('-');
