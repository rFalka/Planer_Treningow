import 'endurance_protocol.dart';
import 'intensity.dart';
import 'language.dart';
import 'protocol_notation.dart';

/// Pozycja na liście „Dodaj element części głównej”: układ z przykładowymi
/// liczbami albo cały protokół z badania. Po wybraniu wszystko da się zmienić.
class ProtocolTemplate {
  const ProtocolTemplate(this.name, this.parts, {this.hint});

  ProtocolTemplate._read(this.name, String text, {this.hint})
    : parts = parseProtocolParts(text, isMain: true);

  final String name;

  /// Zwykle jeden element, a czasem kilka, np. interwały i ciągły wysiłek.
  final List<ProtocolPart> parts;

  /// Do czego służy układ albo skąd pochodzi protokół; `null`, gdy wystarczy
  /// sam przykład.
  final String? hint;

  /// Zapis elementów, np. „6 × 2 min, przerwa 2 min Z1”.
  String get example => formatParts(parts, isMain: true);

  /// Układy, od których zaczyna się własny element.
  static List<ProtocolTemplate> get layouts => [
    ProtocolTemplate._read(
      tr('Równe interwały', 'Equal intervals'),
      '6 × 2 min, 2 min Z1',
    ),
    ProtocolTemplate._read(
      tr('Ciągły wysiłek', 'Continuous effort'),
      '40 min 70% HRmax',
    ),
    ProtocolTemplate._read(
      tr('Piramida', 'Pyramid'),
      '4-6-8-6-4 min Z4, 2 min Z1',
    ),
    ProtocolTemplate._read(
      tr('Serie interwałów', 'Sets of intervals'),
      '3 × (8 × 30 s, 30 s), 3 min Z1',
    ),
    ProtocolTemplate._read(
      tr('Interwały na dystans', 'Distance intervals'),
      '6 × 800 m, 2 min',
    ),
    ProtocolTemplate._read(
      tr('Zmienne tempo', 'Changing pace'),
      '4 × (1 min Z5 + 3 min Z3), 2 min Z1',
      hint: tr(
        'Kilka intensywności jedna po drugiej, bez przerwy',
        'Several intensities one after another, without rest',
      ),
    ),
    ProtocolTemplate._read(
      tr('Narastający wysiłek', 'Rising effort'),
      '(10 min Z2 + 10 min Z3 + 5 min Z4)',
      hint: tr(
        'Każdy odcinek mocniejszy od poprzedniego',
        'Each part harder than the one before',
      ),
    ),
    ProtocolTemplate._read(
      tr('Różne interwały', 'Mixed intervals'),
      '(4 min Z4 / 2 min Z1 + 3 min Z4 / 90 s Z1 + 2 min Z5)',
      hint: tr(
        'Każdy interwał i każda przerwa osobno',
        'Each interval and each recovery on its own',
      ),
    ),
    ProtocolTemplate(
      tr('Przerwa', 'Recovery'),
      [
        RestPart(
          SegmentLength.time(const Duration(minutes: 3)),
          intensity: ZoneIntensity(1),
        ),
      ],
      hint: tr(
        'Odpoczynek między dwoma elementami',
        'Rest between two elements',
      ),
    ),
  ];

  /// Protokoły z badań. Strefy są przybliżone, bo autorzy ustawiali
  /// intensywność w laboratorium; co dokładnie robili i co z tego wyszło,
  /// opisuje `docs/struktury-wytrzymalosci.md`.
  static List<ProtocolTemplate> get studied => [
    ProtocolTemplate._read(
      tr('Norweskie 4 × 4', 'Norwegian 4 × 4'),
      '4 × 4 min 90% HRmax, 3 min 70% HRmax',
      hint: tr(
        'Helgerud 2007: 90–95% i 70% tętna maksymalnego',
        'Helgerud 2007: 90–95% and 70% of the maximum heart rate',
      ),
    ),
    ProtocolTemplate._read(
      '4 × 8 min',
      '4 × 8 min 90% HRmax, 2 min Z1',
      hint: tr(
        'Seiler 2013: około 90% tętna maksymalnego',
        'Seiler 2013: about 90% of the maximum heart rate',
      ),
    ),
    ProtocolTemplate._read(
      '10 × 1 min',
      '10 × 1 min 90% HRmax, 1 min Z1',
      hint: tr(
        'Little 2011: około 90% tętna maksymalnego',
        'Little 2011: about 90% of the maximum heart rate',
      ),
    ),
    ProtocolTemplate._read(
      tr('30/15 w seriach', '30/15 in sets'),
      '3 × (13 × 30 s, 15 s Z1), 3 min Z1',
      hint: tr(
        'Rønnestad 2020: tak mocno, żeby starczyło sił na wszystkie serie',
        'Rønnestad 2020: as hard as you can keep up for all the sets',
      ),
    ),
    ProtocolTemplate._read(
      tr('Interwały progowe', 'Threshold intervals'),
      '5 × 6 min 85% HRmax, 1 min Z1',
      hint: tr(
        'Casado 2023: mleczan od 2 do 4,5 mmol/l i krótkie przerwy',
        'Casado 2023: lactate of 2 to 4.5 mmol/l and short recoveries',
      ),
    ),
    ProtocolTemplate._read(
      tr('Malejące interwały', 'Decreasing intervals'),
      '(3 min Z5 / 2 min Z2 + 2 min Z5 / 80 s Z2 + 1 min Z5 / 40 s Z2 '
      '+ 45 s Z5 / 30 s Z2 + 30 s Z5)',
      hint: tr(
        'Vaccari 2020: 117% i 83% mocy krytycznej, powtarzane do odmowy',
        'Vaccari 2020: 117% and 83% of critical power, repeated to exhaustion',
      ),
    ),
    ProtocolTemplate._read(
      tr('Szybki start', 'Fast start'),
      '5 × (90 s Z5 + 3 min 30 s Z4), 3 min Z1',
      hint: tr(
        'Rønnestad 2020: 100% i 85% maksymalnej prędkości tlenowej',
        'Rønnestad 2020: 100% and 85% of maximal aerobic speed',
      ),
    ),
    ProtocolTemplate._read(
      tr('Przyspieszenia w interwale', 'Surges within an interval'),
      '6 × (30 s Z5 + 1 min Z4 + 30 s Z5 + 1 min Z4 + 30 s Z5 + 90 s Z4), '
      '2 min 30 s Z1',
      hint: tr(
        'Bossi 2020: 100% i 77% maksymalnej mocy tlenowej',
        'Bossi 2020: 100% and 77% of maximal aerobic power',
      ),
    ),
    ProtocolTemplate._read(
      '10-20-30',
      '3 × (5 × (30 s Z1 + 20 s Z3 + 10 s max)), 2 min Z1',
      hint: tr(
        'Gunnarsson 2012: do 30, do 60 i ponad 90% maksymalnej prędkości',
        'Gunnarsson 2012: up to 30, up to 60 and over 90% of maximal speed',
      ),
    ),
    ProtocolTemplate._read(
      tr('Interwały i spokojny wysiłek', 'Intervals and easy effort'),
      '3 × 2 min Z5, 1 min Z1 → 30 min Z2',
      hint: tr(
        'D’Alleva 2023: 95% i 60% szczytowego poboru tlenu',
        'D’Alleva 2023: 95% and 60% of peak oxygen uptake',
      ),
    ),
    ProtocolTemplate._read(
      tr('Sprinty 30 s', '30 s sprints'),
      '4 × 30 s max, 4 min 30 s Z1',
      hint: tr(
        'Burgomaster 2008: od 4 do 6 sprintów, 3 razy w tygodniu',
        'Burgomaster 2008: 4 to 6 sprints, 3 times a week',
      ),
    ),
    ProtocolTemplate._read(
      tr('Sprinty 20 s', '20 s sprints'),
      '3 × 20 s max, 2 min Z1',
      hint: tr(
        'Gillen 2016: z rozgrzewką 2 min i rozchodzeniem 3 min',
        'Gillen 2016: with a 2 min warm-up and a 3 min cooldown',
      ),
    ),
    ProtocolTemplate._read(
      'Tabata',
      '8 × 20 s max, 10 s',
      hint: tr(
        'Tabata 1996: 7–8 powtórzeń do wyczerpania',
        'Tabata 1996: 7–8 reps to exhaustion',
      ),
    ),
    ProtocolTemplate._read(
      tr('Sprinty w spokojnym treningu', 'Sprints in an easy session'),
      '3 × (3 × 30 s max, 4 min Z1), 15 min Z2',
      hint: tr(
        'Almquist 2020: raz w tygodniu, w środku 90 min spokojnej jazdy',
        'Almquist 2020: once a week, within 90 min of easy riding',
      ),
    ),
    ProtocolTemplate._read(
      tr('Marsz interwałowy', 'Interval walking'),
      '5 × 3 min Z4, 3 min Z1',
      hint: tr(
        'Nemoto 2007: szybki i wolny marsz na zmianę, od 4 dni w tygodniu',
        'Nemoto 2007: fast and slow walking in turns, from 4 days a week',
      ),
    ),
  ];
}
