import 'package:planer_treningow/domain/endurance_equipment.dart';
import 'package:planer_treningow/domain/endurance_protocol.dart';
import 'package:planer_treningow/domain/errors.dart';
import 'package:planer_treningow/domain/intensity.dart';
import 'package:planer_treningow/domain/language.dart';
import 'package:planer_treningow/domain/protocol_notation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Protokół w zapisie do pliku, po angielsku.
String _read(String text, {bool isMain = true}) => formatParts(
  parseProtocolParts(text, isMain: isMain),
  language: Language.english,
  isMain: isMain,
);

Matcher _throwsMessage(Pattern message) => throwsA(
  isA<ValidationException>().having(
    (error) => error.message,
    'komunikat',
    contains(message),
  ),
);

void main() {
  group('zapis z planów PDF', () {
    test('rozgrzewka i rozchodzenie', () {
      expect(
        _read(
          '6 minutes Z2 pace →\n2 minutes Z4 pace →\n1 minute Z2 pace →\n'
          '1 minute target pace →\n2 minutes Z2 pace',
          isMain: false,
        ),
        '6 min Z2 → 2 min Z4 → 1 min Z2 → 1 min target pace → 2 min Z2',
      );
      expect(_read('8 minutes Z1 pace', isMain: false), '8 min Z1');
    });

    test('interwały z przerwą', () {
      final part =
          parseProtocolParts(
                '6 x 120s, 150s recovery (Z1 pace)',
                isMain: true,
              ).single
              as IntervalPart;
      expect(part.repeats, 6);
      expect(part.lengths.single.duration, const Duration(minutes: 2));
      expect(part.intensity, const TargetIntensity());
      expect(part.recovery?.length.duration, const Duration(seconds: 150));
      expect(part.recovery?.intensity, ZoneIntensity(1));
      expect(
        _read('3 x 6 min, 2 min recovery (Z1 pace)'),
        '3 × 6 min, 2 min Z1 recovery',
      );
    });

    test('ciągły wysiłek z tętnem', () {
      expect(
        _read('40 minutes at ~70% maximal heart rate (top end of zone 2)'),
        '40 min 70% HRmax',
      );
    });
  });

  test('wszystkie rodzaje protokołów po polsku', () {
    const cases = {
      '6 × 120 s / 120 s': '6 × 2 min, 2 min recovery',
      '6 x 2 min Z4 przerwa 2 min Z1': '6 × 2 min Z4, 2 min Z1 recovery',
      '6 × 1:30, przerwa 1 min 15 s w Z1':
          '6 × 1 min 30 s, 1 min 15 s Z1 recovery',
      '40 min schody 70%': null,
      '40 min przy 70% tętna maksymalnego': '40 min 70% HRmax',
      '1 h 15 min w strefie 2': '75 min Z2',
      '1,5 godziny Z2': '90 min Z2',
      '4-6-8-6-4 min Z4, przerwa 2 min (Z1)':
          '4-6-8-6-4 min Z4, 2 min Z1 recovery',
      '30-60-90 s, 1 min luźno': '30-60-90 s, 1 min recovery',
      '3 × (8 × 30 s / 30 s), 3 min przerwy między seriami Z1':
          '3 × (8 × 30 s, 30 s recovery), 3 min Z1 between sets',
      '3 x (8 x 30s, 30s recovery (Z1 pace)), 3 min (Z1 pace)':
          '3 × (8 × 30 s, 30 s Z1 recovery), 3 min Z1 between sets',
      '2 × (4-6-4 min, 1 min), 5 min':
          '2 × (4-6-4 min, 1 min recovery), 5 min between sets',
      '6 × (2 min / 2 min)': '6 × 2 min, 2 min recovery',
      '4 x (5 min), 3 min Z1': '4 × 5 min, 3 min Z1 recovery',
      '6 × 800 m, 90 s marsz': '6 × 800 m, 1 min 30 s recovery',
      '400-800-400 metrów Z5 / 200 m truchtu':
          '400-800-400 m Z5, 200 m recovery',
      '5 km Z2': '5 km Z2',
      '1500 m': '1500 m',
      '3 × 10 min 12,5 km/h, 3 min 6 km/h':
          '3 × 10 min 12.5 km/h, 3 min 6 km/h recovery',
      '5 × 500 m 1:55/500 m, 2 min': '5 × 500 m 1:55/500 m, 2 min recovery',
      '4 × 1 km @ 1:58,5 / 500m, przerwa 3 min':
          '4 × 1 km 1:58.5/500 m, 3 min recovery',
      '20 min 200 W': '20 min 200 W',
      '40 min Z2 w terenie': null,
      '20 min poziom 8': '20 min level 8',
      '10 min Z2 → 5 × 3 min, 3 min Z1 → 5 min Z3':
          '10 min Z2 → 5 × 3 min, 3 min Z1 recovery → 5 min Z3',
      '10 min Z2 + 4 x 30 s Z5 / 30 s':
          '10 min Z2 → 4 × 30 s Z5, 30 s recovery',
      '6 × 2 min tempo docelowe, 2 min': '6 × 2 min, 2 min recovery',
      '10 min': '10 min',
      '4 × 30 s na maksa / 4:30 Z1': '4 × 30 s all out, 4 min 30 s Z1 recovery',
      '30 s max': '30 s all out',
      '6 × 20 s sprint, 2 min': '6 × 20 s all out, 2 min recovery',
      '40 min 70% max': '40 min 70% HRmax',
      '40 min 70% tętna maks.': '40 min 70% HRmax',
      '3 × 10 min RPE 7, 3 min RPE: 2':
          '3 × 10 min RPE 7, 3 min RPE 2 recovery',
      '2 × 20 min 95% FTP, 5 min 50% ftp':
          '2 × 20 min 95% FTP, 5 min 50% FTP recovery',
      '20 min 90% mocy progowej': '20 min 90% FTP',
      '20 min FTP 90%': '20 min 90% FTP',
    };
    for (final MapEntry(key: text, value: expected) in cases.entries) {
      if (expected == null) {
        // Nieznane słowo nie ginie po cichu.
        expect(() => _read(text), _throwsMessage('Nie rozumiem'), reason: text);
      } else {
        expect(_read(text), expected, reason: text);
      }
    }
  });

  test('odcinki o różnej intensywności stoją w nawiasie', () {
    const cases = {
      '5 × (30 s Z1 + 20 s Z3 + 10 s na maksa)':
          '5 × (30 s Z1 + 20 s Z3 + 10 s all out)',
      // Bez odstępów i ze strzałkami jak poza nawiasem.
      '5x(30s Z1+20s Z3+10s max)': '5 × (30 s Z1 + 20 s Z3 + 10 s all out)',
      '5 x (30 s Z1 → 20 s Z3)': '5 × (30 s Z1 + 20 s Z3)',
      '5 × (90 s Z5 + 3:30 Z4), przerwa 3 min Z1':
          '5 × (1 min 30 s Z5 + 3 min 30 s Z4), 3 min Z1 recovery',
      '3 × (5 × (30 s Z1 + 10 s Z5)), między seriami 2 min':
          '3 × (5 × (30 s Z1 + 10 s Z5)), 2 min between sets',
      '3 × (5 × (30 s Z1 + 10 s Z5), 1 min), 3 min Z1':
          '3 × (5 × (30 s Z1 + 10 s Z5), 1 min recovery), 3 min Z1 between '
          'sets',
      '(10 min Z2 + 10 min Z3 + 10 min)': '(10 min Z2 + 10 min Z3 + 10 min)',
      '1 × (10 min Z2 + 10 min Z3)': '(10 min Z2 + 10 min Z3)',
      '(3 min Z5 + przerwa 2 min Z1 + 2 min Z5)':
          '(3 min Z5 + 2 min Z1 recovery + 2 min Z5)',
      '(3 min Z5 / 2 min Z1 + 2 min Z5, 80 s)':
          '(3 min Z5 + 2 min Z1 recovery + 2 min Z5 + 1 min 20 s recovery)',
      '(1-2 -3 min Z4 + 5 min Z2)':
          '(1 min Z4 + 2 min Z4 + 3 min Z4 + 5 min Z2)',
      '10 min Z2 + 5 × (30 s Z1 + 10 s Z5) + 5 min Z2':
          '10 min Z2 → 5 × (30 s Z1 + 10 s Z5) → 5 min Z2',
      // Nawias, w którym nie ma czego dzielić, znaczy tyle co wcześniej.
      '(10 min Z2)': '10 min Z2',
      '3 × (8 × (30 s / 15 s)), 3 min':
          '3 × (8 × 30 s, 15 s recovery), 3 min between sets',
    };
    for (final MapEntry(key: text, value: expected) in cases.entries) {
      expect(_read(text), expected, reason: text);
    }
  });

  test('przerwa między elementami ma własne miejsce', () {
    expect(
      _read('6 × 2 min, 2 min Z1 → przerwa 4 min Z1 → 20 min Z2'),
      '6 × 2 min, 2 min Z1 recovery → 4 min Z1 recovery → 20 min Z2',
    );
    expect(
      parseProtocolParts('10 min → 3 min recovery → 10 min', isMain: true)[1],
      isA<RestPart>(),
    );
    // W rozgrzewce i sama w części głównej jest zwykłym odcinkiem.
    expect(
      _read('5 min Z2 → 2 min recovery Z1', isMain: false),
      '5 min Z2 → 2 min Z1',
    );
    expect(_read('40 min Z1 recovery'), '40 min Z1');
  });

  test('co aplikacja wypisze, to odczyta, w obu językach', () {
    const protocols = [
      '3 × (5 × (30 s Z1 + 20 s Z3 + 10 s all out)), 2 min Z1 between sets',
      '5 × (1 min 30 s Z5 + 3 min 30 s RPE 8), 3 min Z1 recovery',
      '(3 min Z5 + 2 min Z1 recovery + 2 min 110% FTP + 1 min 20 s recovery)',
      '4 × 30 s all out, 4 min 30 s RPE 2 recovery',
      '6 min Z2 → 2 min Z4 → 1 min target pace → 2 min Z2',
      '6 × 2 min, 2 min Z1 recovery',
      '3 × (8 × 30 s 70% HRmax, 30 s recovery), 3 min Z1 between sets',
      '2 × (4-6-4 min, 1 min recovery)',
      '4-6-8-6-4 min Z4, 2 min Z1 recovery',
      '30-60-90 s, 1 min recovery',
      '5 × 1 km 1:58.5/500 m, 3 min recovery',
      '6 × 800 m 12.5 km/h, 1 min 30 s 6 km/h recovery',
      '20 min level 8 → 20 min 200 W',
    ];
    for (final text in protocols) {
      for (final isMain in [true, false]) {
        final parts = parseProtocolParts(text, isMain: isMain);
        for (final language in Language.values) {
          final written = formatParts(
            parts,
            language: language,
            isMain: isMain,
          );
          expect(
            parseProtocolParts(written, isMain: isMain),
            parts,
            reason: written,
          );
        }
      }
    }
    expect(
      formatParts(
        parseProtocolParts('3 × (8 × 30 s, 30 s), 3 min level 5'),
        language: Language.polish,
      ),
      '3 × (8 × 30 s, przerwa 30 s), między seriami 3 min poziom 5',
    );
  });

  test('błędy mówią, co poprawić', () {
    const cases = {
      'sześć minut': 'Nie widzę długości odcinka',
      '6 × Z4': 'Nie widzę długości odcinka',
      '30-40 min Z2': 'to zakres',
      '10 min, 2 min, 3 min': 'Rozdziel je strzałką',
      '20 min, 5 min przerwy': 'Zapisz ją po strzałce',
      '3 × (8 × 30 s / 30 s, 3 min': 'nawiasu zamykającego',
      '3 × (2 min / 1 min), 3 min': 'Dwie różne przerwy',
      '10 min Z6': 'Strefy są od Z1 do Z5',
      '10 min 20%': 'od 40 do 100%',
      '10 min 90 km/h': 'Prędkość (km/h): podaj od 0,5 do 45',
      '6 × 2 min, 3-4 min': 'to zakres',
      '10 min szybko': 'Nie rozumiem „szybko”',
      '10 min RPE 11': 'RPE: podaj od 1 do 10',
      '10 min RPE 0': 'RPE: podaj od 1 do 10',
      '10 min 300% FTP': 'FTP: podaj od 30 do 250%',
      '5 × (30 s Z1 + 3 × 20 s Z3)': 'tylko pojedyncze odcinki',
      '5 × (30 s Z1 + szybko)': 'Nie widzę długości odcinka',
      '5 × (30 s Z1 + 20 s Z3': 'nawiasu zamykającego',
      '5 × (przerwa 30 s + przerwa 20 s)': 'Same przerwy to nie wysiłek',
      '(10 min Z2 + 5 min Z3), 3 min': 'co najmniej dwóch',
      '150 × (30 s Z1 + 20 s Z3)': 'od 1 do 200',
      '0 × 2 min': 'od 1 do 200',
      '300 × 1 min': 'od 1 do 200',
      '6 × 0 s': 'co najmniej 1 s',
    };
    for (final MapEntry(key: text, value: message) in cases.entries) {
      expect(() => _read(text), _throwsMessage(message), reason: text);
    }
    expect(parseProtocolParts('  \n '), isEmpty);
  });

  group('sprzęt', () {
    test('wartość ma jednostkę i granice', () {
      expect(EnduranceMetric.speed.format(10.5), '10,5 km/h');
      expect(EnduranceMetric.power.format(200), '200 W');
      expect(EnduranceMetric.level.format(8), 'poziom 8');
      expect(EnduranceMetric.split.format(118.5), '1:58,5/500 m');
      expect(EnduranceMetric.split.parse('1:58,5'), 118.5);
      // Tak samo zapisuje się czas całego dystansu.
      expect(formatSplit(5190.4), '86:30,4');
      expect(formatSplit(10986.7), '3:03:06,7');
      expect(EnduranceMetric.speed.parse(' 12,5 '), 12.5);
      expect(
        () => EnduranceMetric.split.parse('125'),
        _throwsMessage('minuty i sekundy'),
      );
      expect(
        () => EnduranceMetric.power.parse('9999'),
        _throwsMessage('od 1 do 2500'),
      );
      expect(
        () => EnduranceMetric.speed.parse('szybko'),
        _throwsMessage('wpisz liczbę'),
      );
      expect(
        () => EnduranceMetric.speed.check(double.nan),
        _throwsMessage('Prędkość'),
      );
    });
  });
}
