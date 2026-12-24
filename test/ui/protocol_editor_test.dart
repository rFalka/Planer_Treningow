import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planer_treningow/domain/app_settings.dart';
import 'package:planer_treningow/domain/endurance_protocol.dart';
import 'package:planer_treningow/domain/language.dart';
import 'package:planer_treningow/domain/plan_block.dart';
import 'package:planer_treningow/domain/protocol_draft.dart';
import 'package:planer_treningow/domain/protocol_template.dart';
import 'package:planer_treningow/ui/protocol/part_card.dart';
import 'package:planer_treningow/ui/protocol/protocol_editor.dart';
import 'package:planer_treningow/ui/theme.dart';
import 'package:planer_treningow/ui/widgets/choice_pill.dart';
import 'package:planer_treningow/ui/widgets/draggable_rows.dart';

import '../endurance.dart';
import 'cells.dart';

/// Kreator w formularzu, takim jak na ekranie. Pamięta ostatni szkic.
class _Host extends StatefulWidget {
  const _Host({required this.initial, this.weeks});

  final ProtocolDraft initial;
  final BlockWeeks? weeks;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  final form = GlobalKey<FormState>();
  late ProtocolDraft draft = widget.initial;
  int _week = 1;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(screenPadding),
      child: Form(
        key: form,
        child: ProtocolEditor(
          draft: draft,
          onChanged: (changed) => setState(() => draft = changed),
          weeks: widget.weeks,
          week: _week,
          onWeekSelected: (week) => setState(() => _week = week),
        ),
      ),
    ),
  );
}

void main() {
  const tall = Size(412, 4000);

  Future<void> show(
    WidgetTester tester, {
    ProtocolDraft? draft,
    BlockWeeks? weeks,
    Size screen = tall,
  }) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: buildTheme(AppStyle.black),
        home: _Host(initial: draft ?? ProtocolDraft(), weeks: weeks),
      ),
    );
  }

  _HostState host(WidgetTester tester) =>
      tester.state<_HostState>(find.byType(_Host));

  /// Zapis protokołu z komórek w tygodniu [week].
  String outline(WidgetTester tester, {int week = 1}) =>
      host(tester).draft.read(week: week).outline;

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) =>
      tap(tester, find.text(text));

  Future<void> tapTooltip(WidgetTester tester, String text) =>
      tap(tester, find.byTooltip(text));

  /// Przesuwa palec z [from] o [by] w pionie. Z [hold] najpierw przytrzymuje.
  Future<TestGesture> drag(
    WidgetTester tester,
    Offset from,
    double by, {
    bool hold = false,
  }) async {
    final gesture = await tester.startGesture(from);
    await tester.pump(Duration(milliseconds: hold ? 600 : 20));
    for (var step = 0; step < 10; step++) {
      await gesture.moveBy(Offset(0, by / 10));
      await tester.pump(const Duration(milliseconds: 40));
    }
    return gesture;
  }

  Future<void> drop(WidgetTester tester, TestGesture gesture) async {
    await gesture.up();
    await tester.pumpAndSettle();
  }

  Finder handleOf(Finder row) =>
      find.descendant(of: row, matching: find.byType(DragHandle)).first;

  ProtocolDraft draftOf(
    String main, {
    String warmUp = '',
    String coolDown = '',
  }) => ProtocolDraft.of(protocol(main, warmUp: warmUp, coolDown: coolDown));

  group('kolejność', () {
    testWidgets('wiersz rozgrzewki przenosi się po przytrzymaniu', (
      tester,
    ) async {
      await show(
        tester,
        draft: draftOf('10 min', warmUp: '5 min Z1 → 3 min Z2 → 1 min Z4'),
      );
      final last = cell('Rozgrzewka 3: długość');
      // Samo przesunięcie bez przytrzymania niczego nie przestawia.
      await drop(tester, await drag(tester, tester.getCenter(last), -130));
      expect(outline(tester), startsWith('5 min Z1 → 3 min Z2 → 1 min Z4'));
      await drop(
        tester,
        await drag(tester, tester.getCenter(last), -130, hold: true),
      );
      expect(outline(tester), startsWith('1 min Z4 → 5 min Z1 → 3 min Z2'));
      // Żadna komórka nie otworzyła się przy tym do pisania.
      expect(tester.testTextInput.isVisible, isFalse);
    });

    testWidgets('element części głównej przenosi się za uchwyt', (
      tester,
    ) async {
      await show(tester, draft: draftOf('6 × 2 min, 2 min Z1 → 20 min Z2'));
      final first = find.byType(PartCard).first;
      await drop(
        tester,
        await drag(
          tester,
          tester.getCenter(handleOf(first)),
          tester.getSize(first).height,
        ),
      );
      expect(outline(tester), '20 min Z2 → 6 × 2 min, przerwa 2 min Z1');
    });

    testWidgets('czytnik ekranu przestawia bez przeciągania', (tester) async {
      final semantics = tester.ensureSemantics();
      await show(tester, draft: draftOf('6 × 2 min, 2 min Z1 → 20 min Z2'));
      final row = find.semantics.byAction(SemanticsAction.customAction).first;
      final node = row.evaluate().single;
      expect(node.getSemanticsData().customSemanticsActionIds, hasLength(1));
      node.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        node.getSemanticsData().customSemanticsActionIds!.single,
      );
      await tester.pumpAndSettle();
      expect(outline(tester), '20 min Z2 → 6 × 2 min, przerwa 2 min Z1');
      semantics.dispose();
    });

    testWidgets('przytrzymany odcinek nie zabiera całego elementu', (
      tester,
    ) async {
      await show(
        tester,
        draft: draftOf('10 min Z2 → 4 × (1 min Z5 + 3 min Z3), 2 min Z1'),
      );
      await drop(
        tester,
        await drag(
          tester,
          tester.getCenter(cell('Odcinek 2: długość')),
          -60,
          hold: true,
        ),
      );
      expect(
        outline(tester),
        '10 min Z2 → 4 × (3 min Z3 + 1 min Z5), przerwa 2 min Z1',
      );
      // Przytrzymana nazwa przenosi cały element.
      await drop(
        tester,
        await drag(
          tester,
          tester.getCenter(find.text('Zmienne tempo')),
          -220,
          hold: true,
        ),
      );
      expect(
        outline(tester),
        '4 × (3 min Z3 + 1 min Z5), przerwa 2 min Z1 → 10 min Z2',
      );
    });

    group('poza widoczną część ekranu', () {
      ScrollPosition scroll(WidgetTester tester) =>
          tester.state<ScrollableState>(find.byType(Scrollable).first).position;

      Future<void> showLong(WidgetTester tester) => show(
        tester,
        screen: const Size(412, 640),
        draft: draftOf(
          '6 × 2 min, 2 min → 4 × 4 min, 3 min → 3 × 3 min, 3 min → '
          '2 × 8 min, 2 min → 10 × 1 min, 1 min → 20 min Z2',
        ),
      );

      /// Podnosi [card] za uchwyt, jedzie palcem na wysokość [to] i stoi tam
      /// przez [seconds].
      Future<TestGesture> carry(
        WidgetTester tester,
        Finder card, {
        required double Function(double start) to,
        required int seconds,
      }) async {
        final handle = handleOf(card);
        await tester.ensureVisible(handle);
        await tester.pumpAndSettle();
        final start = tester.getCenter(handle);
        final gesture = await drag(tester, start, to(start.dy) - start.dy);
        for (var frame = 0; frame < seconds * 25; frame++) {
          await tester.pump(const Duration(milliseconds: 40));
        }
        return gesture;
      }

      testWidgets('w dół przewija się sama, aż do końca listy', (tester) async {
        await showLong(tester);
        final gesture = await carry(
          tester,
          find.byType(PartCard).first,
          to: (_) => 630,
          seconds: 6,
        );
        final end = scroll(tester).pixels;
        expect(end, greaterThan(400));
        // Dalej jest jeszcze formularz, ale nie ma już miejsc na liście.
        expect(end, lessThan(scroll(tester).maxScrollExtent));
        await tester.pump(const Duration(seconds: 1));
        expect(scroll(tester).pixels, end);
        await drop(tester, gesture);
        expect(
          outline(tester),
          '4 × 4 min, przerwa 3 min → 3 × 3 min, przerwa 3 min → '
          '2 × 8 min, przerwa 2 min → 10 × 1 min, przerwa 1 min → '
          '20 min Z2 → 6 × 2 min, przerwa 2 min',
        );
      });

      testWidgets('w górę też', (tester) async {
        await showLong(tester);
        await drop(
          tester,
          await carry(
            tester,
            find.byType(PartCard).last,
            to: (_) => 10,
            seconds: 6,
          ),
        );
        expect(outline(tester), startsWith('20 min Z2 → 6 × 2 min'));
      });

      testWidgets('podniesiona przy krawędzi nie ucieka z ekranu', (
        tester,
      ) async {
        await showLong(tester);
        // Uchwyt stoi przy samej górze, a palec jedzie w dół.
        final second = find.byType(PartCard).at(1);
        await tester.ensureVisible(handleOf(second));
        await tester.pumpAndSettle();
        final before = scroll(tester).pixels;
        await drop(
          tester,
          await carry(tester, second, to: (start) => start + 22, seconds: 1),
        );
        expect(scroll(tester).pixels, before);
      });
    });
  });

  group('elementy części głównej', () {
    testWidgets('dodany od razu widać w całości', (tester) async {
      await show(
        tester,
        screen: const Size(390, 700),
        draft: draftOf('20 min Z2', warmUp: '5 min Z1 → 3 min Z2'),
      );
      await tester.addPart('Serie interwałów');
      final card = tester.getRect(find.byType(PartCard).last);
      expect(card.top, greaterThanOrEqualTo(0));
      expect(card.bottom, lessThan(700));
      expect(
        tester.getRect(find.text('Dodaj element części głównej')).bottom,
        lessThan(700),
      );
    });

    testWidgets('protokół z badania może mieć ich kilka', (tester) async {
      await show(tester);
      await tester.addPart('Interwały i spokojny wysiłek', isStudied: true);
      expect(find.byType(PartCard), findsNWidgets(2));
      await tester.addPart('Przerwa');
      await tester.addPart('Piramida');
      await tester.enterText(cell('Przerwa: długość').at(1), '5');
      expect(
        outline(tester),
        '3 × 2 min Z5, przerwa 1 min Z1 → 30 min Z2 → przerwa 5 min Z1 → '
        '4-6-8-6-4 min Z4, przerwa 2 min Z1',
      );
    });

    testWidgets('powielony jest osobny, a usunięty wraca po cofnięciu', (
      tester,
    ) async {
      await show(tester, draft: draftOf('6 × 2 min, 2 min Z1'));
      await tapTooltip(tester, 'Więcej: Równe interwały');
      await tapText(tester, 'Powiel');
      await tap(tester, find.byTooltip('Interwały: więcej').last);
      const both = '6 × 2 min, przerwa 2 min Z1 → 7 × 2 min, przerwa 2 min Z1';
      expect(outline(tester), both);
      await tap(tester, find.byTooltip('Więcej: Równe interwały').first);
      await tapText(tester, 'Usuń');
      expect(outline(tester), '7 × 2 min, przerwa 2 min Z1');
      await tapText(tester, 'Cofnij');
      expect(outline(tester), both);
      // Po następnej zmianie cofnięcie by ją zgubiło, więc go nie ma.
      await tap(tester, find.byTooltip('Więcej: Równe interwały').first);
      await tapText(tester, 'Usuń');
      await tapTooltip(tester, 'Interwały: mniej');
      expect(find.text('Cofnij'), findsNothing);
    });

    testWidgets('piramida ma tyle komórek, ile stopni', (tester) async {
      await show(tester);
      await tester.addPart('Piramida');
      await tapTooltip(tester, 'Usuń ostatni stopień');
      await tapTooltip(tester, 'Usuń ostatni stopień');
      await tapTooltip(tester, 'Dodaj stopień');
      await tester.enterCell('Stopień 4', '10');
      expect(outline(tester), '4-6-8-10 min Z4, przerwa 2 min Z1');
      // Jednostka jest wspólna dla wszystkich stopni.
      await tap(tester, find.byTooltip('Jednostka: min').first);
      await tapText(tester, 'metry');
      await tester.enterCell('Stopień 1', '400');
      expect(outline(tester), '400-6-8-10 m Z4, przerwa 2 min Z1');
    });

    testWidgets('serie mają osobną przerwę między sobą', (tester) async {
      await show(tester);
      await tester.addPart('Serie interwałów');
      await tapTooltip(tester, 'Serie: mniej');
      await tester.enterCell('Między seriami: długość', '4,5');
      expect(
        outline(tester),
        '2 × (8 × 30 s, przerwa 30 s), między seriami 4 min 30 s Z1',
      );
      // Pusta znaczy, że jest taka sama jak w serii.
      await tester.enterCell('Między seriami: długość', '');
      expect(outline(tester), '2 × (8 × 30 s, przerwa 30 s)');
    });

    testWidgets('zmienne tempo ma dowolnie wiele odcinków', (tester) async {
      await show(tester);
      await tester.addPart('Zmienne tempo');
      await tapText(tester, 'Odcinek');
      await tester.enterCell('Odcinek 3: długość', '1');
      await tester.chooseIntensity('Odcinek 3', 'Z1');
      await tapTooltip(tester, 'Usuń: Odcinek 2');
      expect(outline(tester), '4 × (1 min Z5 + 1 min Z1), przerwa 2 min Z1');
      await tapTooltip(tester, 'Serie: więcej');
      await tester.enterCell('Między seriami: długość', '5');
      expect(
        outline(tester),
        '2 × (4 × (1 min Z5 + 1 min Z1), przerwa 2 min Z1), '
        'między seriami 5 min',
      );
    });

    testWidgets('różne interwały mają przerwy tam, gdzie się je wstawi', (
      tester,
    ) async {
      await show(tester);
      await tester.addPart('Różne interwały');
      await tapText(tester, 'Przerwa');
      await tapText(tester, 'Odcinek');
      await tester.enterCell('Odcinek 7: długość', '1');
      expect(
        outline(tester),
        '(4 min Z4 + przerwa 2 min Z1 + 3 min Z4 + przerwa 1 min 30 s Z1 + '
        '2 min Z5 + przerwa 1 min 30 s Z1 + 1 min Z5)',
      );
    });

    testWidgets('karta pokazuje tylko to, co w danym układzie ma sens', (
      tester,
    ) async {
      final repeats = find.byTooltip('Powtórzenia: więcej');
      final sets = find.byTooltip('Serie: więcej');
      final addRest = find.widgetWithText(TextButton, 'Przerwa');
      await show(tester);
      // Narastający robi się raz, a przerw w środku nie ma.
      await tester.addPart('Narastający wysiłek');
      expect([repeats, sets, addRest], everyElement(findsNothing));
      await show(tester);
      await tester.addPart('Zmienne tempo');
      expect(repeats, findsOneWidget);
      expect(addRest, findsNothing);
      await tester.enterCell('Powtórzenia', '1');
      // Bez powtórzeń nie ma między czym odpoczywać.
      expect([sets, cell('Przerwa: długość')], everyElement(findsNothing));
      await show(tester);
      await tester.addPart('Różne interwały');
      expect([repeats, addRest], everyElement(findsOneWidget));
      expect(sets, findsNothing);
    });

    testWidgets('sama przerwa to jeszcze nie trening', (tester) async {
      await show(tester);
      Future<bool> validate() async {
        final isValid = host(tester).form.currentState!.validate();
        await tester.pumpAndSettle();
        return isValid;
      }

      final error = find.text('Dodaj co najmniej jeden wysiłek.');
      expect(await validate(), isFalse);
      expect(error, findsOneWidget);
      await tester.addPart('Przerwa');
      expect(await validate(), isFalse);
      expect(error, findsOneWidget);
      await tester.addPart('Ciągły wysiłek');
      expect(await validate(), isTrue);
      expect(error, findsNothing);
    });
  });

  group('intensywność', () {
    testWidgets('wybiera się ze stref, słów i RPE', (tester) async {
      await show(tester, draft: draftOf('4 × 4 min, 3 min'));
      for (final (choice, written) in [
        ('Z5', 'Z5'),
        ('na maksa', 'na maksa'),
        ('8', 'RPE 8'),
      ]) {
        await tester.chooseIntensity('Wysiłek', choice);
        expect(outline(tester), '4 × 4 min $written, przerwa 3 min');
      }
      // W wysiłku zawsze coś jest, a w przerwie nie trzeba jej podawać.
      await tap(tester, intensityCell('Wysiłek'));
      expect(find.text('bez podania'), findsNothing);
      await tester.tapAt(const Offset(200, 10));
      await tester.pumpAndSettle();
      await tester.chooseIntensity('Przerwa', 'Z1');
      await tester.chooseIntensity('Przerwa', 'bez podania');
      expect(outline(tester), '4 × 4 min RPE 8, przerwa 3 min');
    });

    testWidgets('dokładną wartość się wpisuje, a błąd stoi przy polu', (
      tester,
    ) async {
      await show(tester, draft: draftOf('4 × 4 min, 3 min'));
      final sheet = find.byType(BottomSheet);
      final field = find.descendant(
        of: sheet,
        matching: find.byType(TextField),
      );
      await tap(tester, intensityCell('Wysiłek'));
      await tapText(tester, '% FTP');
      await tester.enterText(field, '900');
      await tapText(tester, 'Ustaw');
      expect(sheet, findsOneWidget);
      expect(tester.widget<TextField>(field).decoration?.errorText, isNotEmpty);
      await tester.enterText(field, '95');
      await tapText(tester, 'Ustaw');
      expect(outline(tester), '4 × 4 min 95% FTP, przerwa 3 min');
      // Wpisana wraca do pola, a inna miara zaczyna od pustego.
      await tap(tester, intensityCell('Wysiłek'));
      expect(tester.widget<TextField>(field).controller!.text, '95');
      // Ten sam napis stoi też przy polu.
      await tap(tester, find.widgetWithText(ChoicePill, '% FTP'));
      expect(tester.widget<TextField>(field).controller!.text, '95');
      await tapText(tester, 'czas na 500 m');
      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
      await tester.enterText(field, '1:55');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(outline(tester), '4 × 4 min 1:55/500 m, przerwa 3 min');
    });
  });

  group('tygodnie', () {
    testWidgets('zmiana od wybranego przechodzi na dalsze', (tester) async {
      await show(
        tester,
        draft: draftOf('6 × 2 min, 2 min Z1'),
        weeks: (first: 5, count: 4),
      );
      await tap(tester, find.bySemanticsLabel('Tydzień 7'));
      expect(find.textContaining('Tak jak w tygodniu 5'), findsOneWidget);
      await tapTooltip(tester, 'Interwały: więcej');
      expect(find.bySemanticsLabel('Tydzień 7, ze zmianą'), findsOneWidget);
      expect(find.text('Tydzień 7: razem 26 min'), findsOneWidget);
      expect(
        [for (var week = 1; week <= 4; week++) outline(tester, week: week)],
        [
          '6 × 2 min, przerwa 2 min Z1',
          '6 × 2 min, przerwa 2 min Z1',
          '7 × 2 min, przerwa 2 min Z1',
          '7 × 2 min, przerwa 2 min Z1',
        ],
      );
      // Ta sama liczba co wcześniej to już nie zmiana.
      await tapTooltip(tester, 'Interwały: mniej');
      expect(find.bySemanticsLabel('Tydzień 7'), findsOneWidget);
    });

    testWidgets('pasek jest dopiero, gdy jest co zmieniać', (tester) async {
      await show(tester, weeks: (first: 1, count: 4));
      expect(find.bySemanticsLabel('Tydzień 2'), findsNothing);
      await tester.addPart('Ciągły wysiłek');
      expect(find.bySemanticsLabel('Tydzień 2'), findsOneWidget);
      await show(tester, draft: draftOf('10 min'), weeks: (first: 1, count: 1));
      expect(find.bySemanticsLabel('Tydzień 1'), findsNothing);
    });
  });

  testWidgets('komórka poprawia zapis i pokazuje błąd po wyjściu', (
    tester,
  ) async {
    await show(tester, draft: draftOf('10 min', warmUp: '5 min'));
    final length = cell('Rozgrzewka 1: długość');
    await tester.showKeyboard(length);
    tester.testTextInput.enterText('2,5');
    await tester.pumpAndSettle();
    // Dopóki się pisze, tekst zostaje taki, jaki jest.
    expect(tester.textIn('Rozgrzewka 1: długość'), '2,5');
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();
    expect(tester.textIn('Rozgrzewka 1: długość'), '2:30');
    await tester.showKeyboard(length);
    // Po wejściu do komórki cała liczba jest zaznaczona.
    expect(
      tester.widget<TextField>(length).controller!.selection,
      const TextSelection(baseOffset: 0, extentOffset: 4),
    );
    tester.testTextInput.enterText('0');
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();
    expect(host(tester).form.currentState!.validate(), isFalse);
    expect(find.text('Wpisz liczbę.'), findsOneWidget);
  });

  testWidgets('jednostkę zmienia się w komórce', (tester) async {
    await show(tester, draft: draftOf('10 min'));
    await tapTooltip(tester, 'Jednostka: min');
    await tapText(tester, 'kilometry');
    expect(outline(tester), '10 km');
  });

  group('mały ekran i powiększony tekst', () {
    for (final language in Language.values) {
      testWidgets('mieszczą każdy układ po ${language.name}', (tester) async {
        currentLanguage = language;
        addTearDown(() => currentLanguage = Language.polish);
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        // Przepełnienie układu zgłasza wyjątek, który kończy test błędem.
        for (final template in [
          ...ProtocolTemplate.layouts,
          ...ProtocolTemplate.studied,
        ]) {
          await show(
            tester,
            screen: const Size(320, 3000),
            weeks: (first: 1, count: 12),
            draft: ProtocolDraft.of(
              EnduranceProtocol(
                warmUp: ProtocolTemplate.layouts.first.parts,
                main: [
                  ...template.parts,
                  ...ProtocolTemplate.layouts.first.parts,
                ],
                coolDown: ProtocolTemplate.layouts[1].parts,
              ),
            ),
          );
          expect(tester.takeException(), isNull, reason: template.name);
        }
      });
    }
  });
}
