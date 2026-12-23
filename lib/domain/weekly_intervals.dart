import 'endurance_protocol.dart';
import 'errors.dart';
import 'language.dart';
import 'plan_block.dart';
import 'protocol_notation.dart';
import 'text_cleaning.dart';
import 'week_change.dart';

/// Część główna protokołu na kolejne tygodnie, tak jak wpisuje ją trener:
///
///     Tydzień 1: 6 × 2 min, przerwa 2 min Z1
///     Tydzień 2–3: 8 × 2 min, przerwa 2 min Z1
///
/// Numery liczą się w całym planie. Tekst bez numerów obowiązuje przez cały
/// blok.
class WeeklyIntervals {
  WeeklyIntervals._(this.first, this.changes, this.skippedWeeks);

  /// Czyta [text] dla bloku [weeks]; `null`, gdy plan nie ma tygodni.
  ///
  /// Trener wkleja zwykle całą tabelę z planu, więc tygodnie poza blokiem
  /// pomija i zapamiętuje w [skippedWeeks].
  factory WeeklyIntervals.parse(String text, {required BlockWeeks? weeks}) {
    final entries = <int, List<ProtocolPart>>{};
    final unnumbered = StringBuffer();
    int? current;
    final texts = <int, String>{};
    for (final line in cleanText(text).split('\n')) {
      final match = _weekPrefix.firstMatch(line);
      if (match == null) {
        // Dalszy ciąg tygodnia albo protokół bez numerów.
        if (current case final week?) {
          texts[week] = '${texts[week]}\n$line';
        } else {
          unnumbered.writeln(line);
        }
        continue;
      }
      final week = int.parse(match[1]!);
      if (texts.containsKey(week)) {
        throw ValidationException(
          tr('Tydzień $week jest dwa razy.', 'Week $week appears twice.'),
        );
      }
      texts[week] = line.substring(match.end);
      current = week;
    }
    final plain = parseProtocolParts(unnumbered.toString(), isMain: true);
    if (texts.isEmpty) return WeeklyIntervals._(_required(plain), const [], {});
    if (plain.isNotEmpty) {
      throw ValidationException(
        tr(
          'Przed „Tydzień ${texts.keys.first}” jest odcinek bez numeru '
              'tygodnia.',
          'There is an interval without a week number before “Week '
              '${texts.keys.first}”.',
        ),
      );
    }
    if (weeks == null) {
      throw ValidationException(
        tr(
          'Ten plan nie jest podzielony na tygodnie. Zostaw jedną część '
              'główną, bez numerów.',
          'This plan is not split into weeks. Leave one main part, without '
              'week numbers.',
        ),
      );
    }
    for (final MapEntry(key: week, value: text) in texts.entries) {
      try {
        entries[week] = _required(parseProtocolParts(text, isMain: true));
      } on ValidationException catch (error) {
        throw ValidationException(
          tr('Tydzień $week: ${error.message}', 'Week $week: ${error.message}'),
        );
      }
    }
    return WeeklyIntervals._inBlock(entries, weeks);
  }

  factory WeeklyIntervals._inBlock(
    Map<int, List<ProtocolPart>> entries,
    BlockWeeks weeks,
  ) {
    final last = weeks.first + weeks.count - 1;
    final sorted = entries.keys.toList()..sort();
    // Blok zaczyna się od ostatniego zapisu sprzed niego albo z jego początku.
    final start = sorted.where((week) => week <= weeks.first).lastOrNull;
    if (start == null) {
      throw ValidationException(
        tr(
          'Podaj też tydzień ${weeks.first}, bo od niego zaczyna się blok.',
          'Add week ${weeks.first} too, because the block starts there.',
        ),
      );
    }
    var previous = entries[start]!;
    final changes = <WeekChange>[];
    for (final week in sorted) {
      if (week <= weeks.first || week > last) continue;
      final parts = entries[week]!;
      if (_same(parts, previous)) continue;
      changes.add(
        WeekChange(fromWeek: week - weeks.first + 1, intervals: parts),
      );
      previous = parts;
    }
    return WeeklyIntervals._(entries[start]!, changes, {
      for (final week in sorted)
        if (week < weeks.first || week > last) week,
    });
  }

  static List<ProtocolPart> _required(List<ProtocolPart> parts) => parts.isEmpty
      ? throw ValidationException(
          tr(
            'Wpisz część główną, np. 6 × 2 min, przerwa 2 min Z1.',
            'Enter the main part, e.g. 6 × 2 min, 2 min Z1 recovery.',
          ),
        )
      : parts;

  static bool _same(List<ProtocolPart> first, List<ProtocolPart> second) =>
      formatParts(first) == formatParts(second);

  static final _weekPrefix = RegExp(
    r'^\s*(?:week|tydzień|tygodnie|weeks|tydz\.?|tyg\.?|w)\s*(\d{1,2})'
    r'(?:\s*[-–]\s*\d{1,2})?\s*:\s*',
    caseSensitive: false,
  );

  /// Część główna w pierwszym tygodniu bloku.
  final List<ProtocolPart> first;

  /// Zmiany w dalszych tygodniach bloku.
  final List<WeekChange> changes;

  /// Tygodnie planu z tekstu, które nie należą do bloku.
  final Set<int> skippedWeeks;

  /// Tekst do pola formularza. Kolejne tygodnie bez zmian mają jeden wiersz.
  static String format(
    List<ProtocolPart> first,
    List<WeekChange> changes, {
    required BlockWeeks? weeks,
  }) {
    final inBlock = [
      for (final change in changes)
        if (change.intervals != null && change.fromWeek <= (weeks?.count ?? 0))
          change,
    ];
    if (weeks == null || inBlock.isEmpty) {
      return formatParts(first, isMain: true);
    }
    final starts = [1, for (final change in inBlock) change.fromWeek];
    final parts = [first, for (final change in inBlock) change.intervals!];
    return [
      for (final (index, start) in starts.indexed)
        '${_label(weeks, start, _endOf(starts, index, weeks))}: '
            '${formatParts(parts[index], isMain: true)}',
    ].join('\n');
  }

  static int _endOf(List<int> starts, int index, BlockWeeks weeks) =>
      index + 1 < starts.length ? starts[index + 1] - 1 : weeks.count;

  static String _label(BlockWeeks weeks, int from, int to) {
    final (first, last) = (weeks.first + from - 1, weeks.first + to - 1);
    return first == last
        ? tr('Tydzień $first', 'Week $first')
        : tr('Tydzień $first–$last', 'Week $first–$last');
  }
}
