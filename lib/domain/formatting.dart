/// Czas opisowo: „45 s”, „6 min”, „1 min 30 s”.
String formatDuration(Duration duration) {
  final minutes = duration.inMinutes;
  final seconds = duration.inSeconds % 60;
  return [
    if (minutes > 0) '$minutes min',
    if (seconds > 0 || minutes == 0) '$seconds s',
  ].join(' ');
}

/// Ciężar z polskim przecinkiem i bez zbędnego zera: „60”, „62,5”.
String formatWeight(double kilograms) {
  final text = kilograms == kilograms.roundToDouble()
      ? kilograms.toStringAsFixed(0)
      : kilograms.toString();
  return text.replaceFirst('.', ',');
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
