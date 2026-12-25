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

/// Suma powtórzeń z limitem serii, np. „30 powt. w maks. 4 seriach”; [reps]
/// to sama suma, np. „30 powt. na stronę”.
String formatWithinSets(String reps, int sets) => sets == 1
    ? tr('$reps w 1 serii', '$reps in 1 set')
    : tr('$reps w maks. $sets seriach', '$reps in up to $sets sets');

/// Ciężar bez zbędnego zera: „60”, „62,5”.
String formatWeight(double kilograms) => formatNumber(roundWeight(kilograms));

/// Liczba bez zbędnego zera i ze znakiem ułamka z bieżącego języka.
String formatNumber(double value) {
  final text = value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toString();
  return text.replaceFirst('.', decimalSeparator);
}

/// Liczba z dokładnie [digits] miejscami po przecinku, np. „1,30”.
String formatDecimals(double value, int digits) =>
    value.toStringAsFixed(digits).replaceFirst('.', decimalSeparator);

/// Dystans, np. „800 m”, „5 km” albo „4,85 km”.
String formatDistance(num meters) {
  final shown = shownDistance(meters);
  return shown < 1000
      ? '${shown.round()} m'
      : '${formatNumber(shown / 1000)} km';
}

/// Metry z dokładnością z [formatDistance]: co 1 m, a od kilometra co 10 m.
double shownDistance(num meters) {
  final rounded = meters.roundToDouble();
  return rounded < 1000 ? rounded : (rounded / 10).roundToDouble() * 10;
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
String countOf(int count, String one, String few, String many) =>
    '$count ${nounFor(count, one, few, many)}';

/// Sam rzeczownik w formie pasującej do liczby [count], np. „treningi”.
String nounFor(int count, String one, String few, String many) {
  final tens = count % 100;
  final units = count % 10;
  if (count == 1) return one;
  return units >= 2 && units <= 4 && (tens < 12 || tens > 14) ? few : many;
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
