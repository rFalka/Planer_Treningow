# Docelowa funkcjonalność aplikacji

Planer Treningów prowadzi podopiecznego przez trening rozpisany przez trenera
i zapisuje wyniki. Trener układa plany w aplikacji i udostępnia je kodem.

Ten dokument opisuje wersję końcową. To, co działa w bieżącym wydaniu, jest
opisane w [README](../README.md).

## 1. Prowadzenie przez trening

1. Użytkownik wybiera zapisaną jednostkę treningową.
2. Aplikacja pokazuje pierwsze ćwiczenie rozgrzewki. Do następnego przechodzi
   się przesunięciem w bok.
3. Jeśli ćwiczenie ma określony czas trwania, po kliknięciu rusza odliczanie.
4. Po rozgrzewce ten sam cykl powtarza się dla ćwiczeń głównych. Widoczne są:
   liczba serii, liczba powtórzeń, RIR/SIR i tempo.
5. Opis ćwiczenia i uwagi trenera otwierają się po kliknięciu ikony.
6. Po każdej serii można zapisać liczbę powtórzeń, ciężar albo czas (jeśli
   dotyczą) oraz opcjonalnie RIR lub SIR.
7. Po zapisaniu serii samo rusza odliczanie przerwy. Można je też włączyć
   przyciskiem. Koniec przerwy sygnalizuje dźwięk i wibracja.

### Serie rozgrzewkowe

Część ćwiczeń ma serie wstępne podane jako procent ciężaru docelowego, np.
„10 powt. sama sztanga, 6 powt. @ 60%, 3 powt. @ 80%”. Ciężar serii to procent,
sama sztanga, masa ciała albo stałe kilogramy.

- Użytkownik wpisuje ciężar docelowy, aplikacja wylicza ciężary serii
  rozgrzewkowych.
- Serie rozgrzewkowe wyglądają jak serie robocze, ale aplikacja nie prosi
  o wpisanie wyników i nie pokazuje RIR.

## 2. Trening wytrzymałościowy

- Aplikacja pokazuje tempo lub strefę (np. Z2, tempo docelowe) i odmierza czas
  kolejnych odcinków: rozgrzewki, interwałów, przerw i schłodzenia.
- Protokół może się zmieniać z tygodnia na tydzień, np. 6 × 120 s w tygodniu 1
  i 4 × 240 s w tygodniu 8.

Ustalenia z 23 grudnia 2026:

- rodzaje: równe interwały, ciągły wysiłek, piramida, serie interwałów
  z dłuższą przerwą i odcinki na dystans; przed każdym można zaprogramować
  rozgrzewkę, a po nim rozchodzenie,
- odcinki zmieniają się same z dźwiękami, można je wstrzymać i pominąć;
  telefon jest na widoku, więc ekran nie gaśnie,
- sprzęt: bieżnia (prędkość i nachylenie), schody (poziom), AirBike i rower
  (moc), wioślarz i SkiErg (czas na 500 m), a inny z nazwą wpisaną ręcznie,
- intensywność: strefa, „tempo docelowe”, % tętna maksymalnego, stałe
  nachylenie, dokładna prędkość, moc albo tempo; strefy liczą się od tętna
  maksymalnego albo z granic przepisanych z zegarka,
- po treningu jeden wpis dla całego protokołu i RPE 1–10, wszystko
  opcjonalne,
- lżejszy tydzień i taper: mniej więcej połowa interwałów albo czasu przy tej
  samej intensywności,
- (od 0.4.0) część główna z dowolnych elementów po kolei, następny odcinek
  dużym napisem w trakcie treningu i trzy nowe miary intensywności: „na
  maksa”, RPE 1–10 i % mocy progowej (FTP),
- Postępy: prędkość albo moc na tym samym sprzęcie z zapisem protokołu,
  minuty w tygodniu (intensywne i Z1–Z2), dystans i przewyższenie, także na
  schodach; poziom na metry przelicza się według maszyny
  ([schody-przewyzszenie.md](schody-przewyzszenie.md)).

### Analiza tętna

Ustalenia z 23 grudnia 2026:

- podopieczny dołącza do treningu wytrzymałościowego plik `.fit` z zegarka
  (np. pobrany z Garmin Connect), od razu po treningu albo później
  w Postępach; aplikacja zapisuje godziny odcinków od wersji 0.3.4, więc
  plik pasuje też do wcześniejszych treningów,
- tętno idzie do trenera w cotygodniowym kodzie; jego długość nie jest
  problemem,
- podopieczny widzi skrót: wykres, średnie i maksymalne tętno; pełna analiza
  jest u trenera,
- trener widzi dla każdego interwału średnie i maksymalne tętno, spadek
  w przerwie i najniższe tętno w przerwie, a dla całego treningu średnie
  tętno i dryf (cardiac drift); może też zaznaczyć fragment wykresu,
- z proponowanych dodatków wybrane wszystkie cztery: czas powyżej 90% tętna
  maksymalnego, interwały nałożone na siebie, porównanie z poprzednim razem
  i obciążenie treningu (TRIMP oraz RPE × minuty, z sumą tygodnia),
- protokół zrobiony samym zegarkiem też trafia do historii (wersja 0.3.7):
  z podglądu treningu wczytuje się plik, a plan sam znajduje swoje miejsce
  na wykresie; wynik ma taką samą postać jak po treningu z aplikacją.

Wzory i ich pewność: [analiza-tetna.md](analiza-tetna.md).

## 3. Kreator treningów

Użytkownik przepisuje do aplikacji plan przygotowany w PDF: nazwę ćwiczenia,
serie, powtórzenia lub czas, tempo, RIR/SIR, przerwy i uwagi.

### Tygodnie i bloki

Ustalenia z 23 grudnia 2026:

- plan dzieli się na bloki z nazwą, liczbą tygodni i własnymi treningami;
  nowy blok zaczyna się jako kopia poprzedniego, a przycisk „Deload”
  dokłada lżejszy tydzień,
- co tydzień mogą się zmieniać: liczba serii, powtórzenia i RIR, czas serii
  i protokół interwałów,
- podopieczny wybiera poniedziałek na początek; po tygodniu bez treningu
  aplikacja pyta, czy go powtórzyć, czy iść dalej, a reszta planu przesuwa
  się razem z testem, chyba że test ma stałą datę,
- na liście treningów na górze są dzisiejsze, ale każdy można zrobić
  dowolnego dnia,
- „Poprzednio” porównuje serie o tym samym zakresie powtórzeń, także przy
  innej liczbie serii.

### Wpisywanie w komórkach

Uwagi autora z testów 0.3.8 i ustalenia z 24 grudnia 2026 (wersja 0.4.0):

- serie rozgrzewkowe zamiast w polu tekstowym są w wierszach: przycisk dodaje
  serię, a powtórzenia i ciężar (% ciężaru docelowego, stałe kilogramy, sama
  sztanga, masa ciała) mają osobne komórki,
- trening wytrzymałościowy dzieli się na rozgrzewkę, część główną
  i rozchodzenie; w rozgrzewce i rozchodzeniu przycisk dodaje wiersz z czasem
  i intensywnością, a w części głównej element: jeden z układów albo gotowy
  protokół z badań ([struktury-wytrzymalosci.md](struktury-wytrzymalosci.md)),
- liczba interwałów, ich czas, przerwy i obie intensywności mają osobne
  komórki, a przerwa między elementami jest osobnym elementem,
- kolejność wierszy i elementów zmienia się przez przytrzymanie
  i przesunięcie, także poza widoczną część ekranu,
- w planie na tygodnie nad częścią główną jest pasek tygodni; zmiana
  w wybranym tygodniu przechodzi na dalsze,
- wklejanie z PDF zostaje jako mały przycisk, a te same komórki służą do
  układania schematu w analizie pliku `.fit`,
- „Ćwiczenie” zajmuje całą szerokość pod „Superserią”
  i „Specjalistycznymi”, a usuwanie wszystkich ćwiczeń jest na górze listy,
- z przykładowych planów zniknął „OHP + podciąganie”.

### Techniki specjalistyczne

Ustalenia z 23 grudnia 2026 (wersja 0.3.7):

- w kreatorze są obok siebie „Superseria” i „Specjalistyczne”, a pod nimi
  „Ćwiczenie”; „Specjalistyczne” otwiera menu niszowych technik,
- klaster to jedna seria z kilku mini-serii (np. 2 + 30 s + 2 + 30 s + 2),
  a po niej długa przerwa; wynik zapisuje się raz, po całym klastrze,
- AMRAP na czas: najpierw przygotowanie jak w statyce, potem jak najwięcej
  powtórzeń w podanym czasie, a na koniec powtórzenia i ewentualnie ciężar,
- do tego powtórzenia na czas w jednej serii (izometria, ekscentryka), drop
  set, rest-pause / myo-reps, top set z back-offem i EMOM,
- strony ćwiczenia jednostronnego mogą mieć różną liczbę serii.

Ustalenia z 25 grudnia 2026 (wersja 0.5.0):

- piramida: serie w drodze do top setu, top set i back-off sety w jednym
  zapisie i na jednym ekranie; serie w drodze zapisują się jak robocze,
  z powtórzeniami, ciężarem i RIR, a każda seria po top secie może być inna,
- suma powtórzeń: zadana liczba powtórzeń (np. 30) w dowolnej liczbie serii;
  większy ciężar aplikacja proponuje, gdy suma zmieściła się w limicie serii.

Zasady liczenia i badania opisuje
[techniki-specjalistyczne.md](techniki-specjalistyczne.md).

## 4. Udostępnianie kodem

1. Trener pisze plan w PDF i przenosi go ręcznie do aplikacji.
2. Zapisuje trening, a aplikacja generuje dla niego kod.
3. Podopieczny wpisuje kod u siebie i dostaje dostęp do treningu.

Pierwsza wersja (v0.3.0) działa bez serwera: kod to cały plan zapisany
w wiadomości, którą podopieczny wkleja. Plan od trenera nie ma edycji,
a nowsza wersja z kolejnego kodu zastępuje poprzednią. Krótki kod do
przepisania wymagałby serwera, który przechowuje plany.

### Panel trenerski

Trener widzi postępy każdego podopiecznego, któremu udostępnił plan, tak jak
widzi własne. Wersja 0.3.3 robi to bez serwera: podopieczny wysyła wyniki
wiadomością z kodem, tak jak trener wysyła plan, a zakładka „Podopieczni”
pokazuje jego tygodnie i ćwiczenia. Ustalenia z 23 grudnia 2026:

- wysyłka raz w tygodniu: po ostatnim treningu przewidzianym w tygodniu,
  a gdy podopieczny go nie zrobi, po dniu, na który był przewidziany;
  niewysłane wyniki czekają w zakładce Treningi,
- trener dostaje tylko treningi z planów, które sam wysłał,
- przed wysłaniem jest podsumowanie tygodnia: komentarz do każdego treningu
  (można go wpisać już po treningu) i powód opuszczonego treningu: choroba,
  brak czasu, zmęczenie albo własny; jedno i drugie jest opcjonalne,
- zakładkę „Podopieczni” włącza się w ustawieniach, a po pierwszych
  wklejonych wynikach włącza się sama,
- żeby aplikacja znała ostatni trening tygodnia, trening w kreatorze ma
  opcjonalny dzień tygodnia.

Wysyłka wyników jest zawsze decyzją podopiecznego, a masa ciała osobną zgodą.

Później możliwy jest serwer i automatyczna synchronizacja; ekrany zostają,
zmienia się tylko sposób dostarczenia danych.

## 5. Historia i postępy

Aplikacja zapisuje wyniki treningów i pokazuje postępy w osobnej zakładce.

- Przy każdej serii widać wynik „Poprzednio”: tę samą serię z tego samego
  treningu tydzień wcześniej, czyli z najbardziej zbliżonym zakresem
  powtórzeń i liczbą serii.
- Ciężar podpowiada się z poprzedniego razu. Jeśli wtedy wszystkie serie były
  na górnej granicy zakresu przy dobrym RIR, aplikacja sama proponuje
  najmniejszy skok ciężaru, np. 1,25 kg w podciąganiu i dipach, 2,5 kg
  w bojach ze sztangą.
- Każde ćwiczenie ma swoją historię i wykres: największy ciężar w treningu
  oraz szacowany 1RM.
- Szacunek 1RM ma dwa modele do wyboru w ustawieniach. Klasyczny (domyślny)
  to wzór Epleya z doliczonym RIR, z najlepszej serii. Eksperymentalny
  dopasowuje krzywą powtórzeń do osoby i ćwiczenia z treningów o różnych
  ciężarach, śledzi siłę w czasie i podaje przedział 80%; do wpisanego RIR
  dolicza poprawkę (domyślnie +1, do zmiany w ustawieniach). Aplikacja
  porównuje trafność obu modeli na historii użytkownika.
- Trening zapisany w historii można usunąć.
- W ćwiczeniach z masą ciała (podciąganie, dipy) ciężar to masa ciała plus
  obciążenie. Masę ciała wpisuje się na początku treningu z takim
  ćwiczeniem; bez nowego wpisu liczy się ostatnia. Postępy pokazują też
  przebieg masy ciała.

## 6. Narzędzia

Osobna zakładka z narzędziami, do których nie wchodzi się z ekranu treningu,
żeby go nie zaśmiecać. Pierwsze narzędzie to kalkulator 1RM, wersja 0.3.2
dodaje kalkulator talerzy, 0.3.4 minutnik interwałów poza treningiem, 0.3.6
analizę plików `.fit`, a 0.5.0 tabelę % 1RM i przelicznik RIR ↔ RPE. Tabela ma
dwa widoki do przełączania: od procentu do powtórzeń i od powtórzeń z zapasem
do procentu. Skąd są liczby, opisuje
[tabela-procentow.md](tabela-procentow.md).

### Analiza pliku .fit

Narzędzie samodzielne: bez planu, bez podopiecznego i bez zapisywania.
Ustalenia z 23 grudnia 2026:

- cała analiza tętna z wersji 0.3.5, a oprócz niej tempo i dystans, moc,
  kadencja i technika biegu, wysokość i trasa (sam kształt, bez mapy w tle),
- interwały znajduje program albo pochodzą z wpisanego protokołu; okrążeń
  zegarka i podziału na równe odcinki nie ma,
- po zamknięciu narzędzia analiza znika,
- porównanie dwóch plików, najlepsze odcinki, raport dla podopiecznego jako
  tekst albo obraz oraz korekta zapisu.

Uwagi autora z testów 0.3.6, zrobione w 0.3.8:

- przy wskazanym punkcie każdego wykresu jest też tętno,
- można z góry narzucić schemat treningu (rozgrzewka, interwał, przerwa,
  rozchodzenie), np. norweski 4 × 4, żeby dokładniej analizować i porównywać
  treningi tego samego typu; własne schematy zapisują się w ustawieniach i to
  jedyna rzecz, którą narzędzie zapisuje,
- więcej analiz tętna, opartych na badaniach
  ([tetno-przeglad-badan.md](tetno-przeglad-badan.md)): przebieg interwałów,
  spadek po 2 min, koszt tej samej pracy w długim wysiłku, szacowany VO2max ze
  schodów, podejścia na wędrówkach, ostrzeżenia o niepewnym pomiarze i seria
  kilku treningów w czasie,
- sprawdzenie na 41 losowych treningach, w tym wędrówkach bez żadnego
  schematu. Znalezione i poprawione błędy: dziury w tętnie przy oszczędnym
  zapisie zegarka i przez to za niski TRIMP, TRIMP zależny od ustawienia stref
  w zegarku, strome podejście liczone jako postój, wycieczka z długimi
  przystankami uznana za interwały, kroki na schodach niesłusznie dzielone na
  pół (na brzegach interwałów, gdy przerwa była dwa razy wolniejsza, i przy
  średnim tętnie u sprawnej osoby), moc z czujnika, który nic nie zmierzył,
  średnie tętno pod wykresem czasem o 1 wyższe niż nad nim, średni czas
  interwału za duży, gdy interwały były nierówne, różnice, które czasem nie
  zgadzały się z liczbami obok, najbardziej stromy odcinek obcięty do 45%
  i nierozpoznane wędrówki oraz narty.

Wersja 0.5.0 dodaje do serii treningów wykres tętna wszystkich treningów na
jednej osi i raport z serii dla podopiecznego.

Wzory, progi i sprawdzenie na prawdziwych plikach opisuje
[analiza-fit.md](analiza-fit.md).

## 7. Asystent progresji

Asystent podpowiada, jaki ciężar dobrać, na podstawie historii ćwiczenia,
planowanego zakresu powtórzeń i RIR. Rozwija prostą podpowiedź z punktu 5.
Zasady ustalone 21 grudnia 2026 (szczegóły w dokumencie „Model 1RM
i asystent progresji: przegląd badań i propozycja”):

- dwa tryby ćwiczenia: podwójna progresja przy zakresie powtórzeń i ciężar
  dobierany do RIR przy wąskim zakresie, wybierane automatycznie
  z możliwością zmiany w kreatorze,
- w podwójnej progresji zwykle 1 krok w górę, 2 kroki tylko przy dużym
  zapasie,
- korekta ciężaru po serii w trakcie treningu jako przycisk do
  zaakceptowania,
- sygnały do zmiany planu (zastój, spadek, powrót po przerwie, kalibracja
  RIR, taper przed testem),
- każdy asystent ma własny przełącznik w ustawieniach,
- w planie od trenera trener decyduje, czy aplikacja podpowiada zmiany;
  sygnały brzmią wtedy „do omówienia z trenerem”,
- seria AMRAP oznaczana w kreatorze i przy zapisie serii, data testu
  w planie z wyborem ćwiczeń.

Szczegóły ustalone przed wersją 0.2.2:

- korekta po 1. serii przy różnicy RIR co najmniej 1, po kolejnych co
  najmniej 2, a zawsze przy powtórzeniach poniżej zakresu; ciężar rośnie
  najwyżej o jeden skok,
- AMRAP to „A” w zapisie RIR, np. 2-2-A, i pole „Do upadku” przy serii,
- sygnały tylko na podsumowaniu po treningu: zastój, spadek, kalibracja
  RIR i powrót po przerwie,
- powrót po przerwie: po tygodniu pełnej przerwy (nie lżejszego tygodnia)
  pierwszy trening 5% lżej, każdy kolejny tydzień przerwy dokłada 2,5%
  względem ostatniego zapisanego treningu; przerwę liczy się od ostatniego
  treningu w ogóle (8–14 dni to tydzień, 15–21 dwa tygodnie); od wersji
  0.3.1 ulga maleje o 5% na tydzień zamiast znikać po jednym treningu,
- lżejszy tydzień z przycisku: na 7 dni serie mniej więcej o połowę
  (najmniej 2), RIR o 2 wyżej, powtórzenia bez zmian, bez ćwiczeń
  izolowanych oznaczonych w kreatorze; nigdy pełna przerwa,
- wersja w przeglądarce po całym asystencie, razem z datą testu (0.2.3).

Wersja 0.2.1 ma podpowiedź ciężaru przed treningiem w obu trybach,
przełącznik w ustawieniach, wybór trybu w kreatorze i przełącznik planu.
Wersja 0.2.2 dodaje korektę w trakcie treningu, AMRAP, ćwiczenia izolowane,
sygnały po treningu, lżejszy tydzień i powrót po przerwie.

Ustalenia do wersji 0.2.3 (data testu):

- w planie może być kilka dat testu, przy każdej ćwiczenia z rodzajem testu:
  1RM, xRM (np. 3RM), maks. powtórzeń z masą ciała, AMRAP na ciężarze,
- trener wybiera taper wbudowany (7 albo 14 dni) albo własny w planie;
  taper nie zależy od przełącznika asystenta,
- wbudowany taper po sprawdzeniu w badaniach: serie od razu mniej więcej
  o połowę, te same powtórzenia i RIR, bez izolacji, ostatnie 2 dni wolne
  albo bardzo lekko,
- dzień testu to ekran podejść: ok. 91%, 96% i 100% prognozy z korektą po
  każdym podejściu,
- gotowość (prognoza z przedziałem i kierunek, zmiany do ok. 4% to szum)
  na karcie planu i na ekranie ćwiczenia w Postępach.

Wersja 0.2.3 ma to wszystko.

Wersja 0.3.0 dodaje wersję w przeglądarce na iPhone'a: dane w bazie
przeglądarki, praca bez internetu, niewygaszanie ekranu, dźwięk końca
przerwy, kopia zapasowa przez okno „Udostępnij” i strona na GitHub Pages.
Ograniczenia iPhone'a opisuje README, w części „iPhone: wersja
w przeglądarce”.

Wersja 0.3.1 poprawia 21 błędów znalezionych w przeglądzie kodu (ważniejsze
wymienia rejestr LLM w README) i zmienia powrót po przerwie:

- ulga maleje o 5% na tydzień od pierwszego treningu, np. −17,5%, −12,5%,
  −7,5%, −2,5% i pełne ciężary; procent liczy się od ciężarów sprzed przerwy
  i obejmuje wszystkie ćwiczenia w tygodniu,
- w tym czasie progresja czeka, korekta może tylko obniżyć ciężar, a sygnały
  zastoju i spadku pomijają te treningi,
- nowa przerwa dodaje się do tego, co zostało, najwyżej do 30%,
- po przerwie od 2 tygodni pierwszy tydzień ma ok. 1/3 serii mniej (najmniej
  2), poza planem od trenera.

Wersja 0.3.2 dodaje angielską wersję aplikacji, odliczanie na wejście
w pozycję przed ćwiczeniem na czas (domyślnie 10 s) i kalkulator talerzy.

Wersja 0.3.3 dodaje wyniki dla trenera (punkt 4). W zakładce „Podopieczni”
trener widzi też sygnały asystenta (zastój, spadek), liczone z wyników
podopiecznego.

Wersja 0.3.4 dodaje tygodnie i bloki planu (punkt 3), trening
wytrzymałościowy (punkt 2) i minutnik interwałów (punkt 6).

Wersja 0.3.5 dodaje tętno z zegarka i jego analizę (punkt 2).

Wersja 0.3.6 dodaje analizę dowolnego pliku `.fit` (punkt 6).

Wersja 0.3.7 dodaje techniki specjalistyczne, różną liczbę serii na stronę
(punkt 3) i wpisywanie do historii treningu zrobionego samym zegarkiem
(punkt 2).

Wersja 0.3.8 rozwija analizę plików `.fit` (punkt 6).

Wersja 0.4.0 zmienia sposób wpisywania serii rozgrzewkowych i treningów
wytrzymałościowych (punkt 3) i dodaje nowe układy interwałów (punkt 2).

Wersja 0.4.1 pokazuje opcje w oknach na osobnych kartach, takich jak
w Narzędziach: układy, protokoły z badań, techniki specjalistyczne, schematy
i strefy w analizie pliku `.fit`. Wcześniej zlewały się ze sobą na jednym tle.

Wersja 0.5.0 dodaje piramidę i sumę powtórzeń (punkt 3), dwa narzędzia oraz
wykres i raport z serii treningów (punkt 6).

## 8. Publikacja

Docelowo aplikacja ma być dostępna w Google Play i App Store.

## Przypadki z prawdziwych planów, które trzeba obsłużyć

| Przypadek | Przykład |
|---|---|
| Superserie | dwa ćwiczenia na zmianę, przerwa między ćwiczeniami |
| Ćwiczenia jednostronne | różna liczba serii na stronę (P: 3, L: 2), osobna przerwa między stronami |
| Liczba serii zależna od tygodnia | 2 serie w tygodniach 1–2, 3 serie w tygodniach 3–8 |
| RIR podany osobno dla każdej serii | 2-2-2-1-1 |
| Serie ekscentryczne i izometryczne | 3 × 4–6 s w jednej serii |
| Dystans zamiast powtórzeń | 2–3 długości toru 10 m |
| Bloki i mezocykle | akumulacja, deload, intensyfikacja, szczyt, test |

## Podział na wersje

| Wersja | Zakres |
|---|---|
| **v0.1.0** | model ćwiczeń, gotowe przykładowe treningi, przebieg treningu z odliczaniem i zapisem wyników, lista ukończonych treningów, pipeline'y |
| **v0.2.0** | serie rozgrzewkowe z wyliczaniem ciężaru, kreator treningów, prowadzenie superserii, przerwa między stronami, wybór wyglądu, trening odporny na zamknięcie aplikacji, kopia zapasowa, stały podpis Androida, osobny zapis stron |
| **v0.3.0** | „Poprzednio” przy seriach, podpowiedź ciężaru ze skokiem, historia i wykresy ćwiczeń, masa ciała w ćwiczeniach z masą ciała, usuwanie treningów z historii, zakładka Narzędzia z kalkulatorem 1RM, udostępnianie planu wiadomością z kodem |
| **v0.3.3** | wyniki dla trenera wiadomością z kodem raz w tygodniu, komentarze i powody opuszczonych treningów, dzień tygodnia w planie, zakładka Podopieczni |
| **v0.3.4** | plan podzielony na tygodnie i bloki, deload, trening wytrzymałościowy i interwałowy ze strefami tętna, postępy wytrzymałości, minutnik interwałów, sześć nowych kolorów |
| **v0.3.5** | tętno z pliku `.fit` przy treningu wytrzymałościowym, skrót dla podopiecznego i pełna analiza dla trenera, obciążenie tygodni |
| **v0.3.6** | samodzielna analiza plików `.fit`: szukanie interwałów, tętno względem pracy, najlepsze odcinki, technika, trasa, korekta zapisu, porównanie dwóch plików i raport do wysłania |
| **v0.3.7** | menu „Specjalistyczne”: klaster, top set z back-offem, rest-pause / myo-reps, drop set, powtórzenia na czas, AMRAP na czas i EMOM; różna liczba serii na stronę; trening zrobiony samym zegarkiem w historii |
| **v0.3.8** | rozbudowana analiza plików `.fit`: narzucony schemat treningu, seria treningów tego samego typu, więcej analiz tętna i wydolności, wędrówki z podejściami, ostrzeżenia o niepewnym pomiarze, wiele plików naraz |
| **v0.4.0** | serie rozgrzewkowe i trening wytrzymałościowy wpisywane w komórkach, część główna z wielu elementów, trzy nowe układy, osobna przerwa i 15 protokołów z badań, „na maksa”, RPE i % FTP, wyraźna zapowiedź następnego odcinka, stały ciężar serii rozgrzewkowej |
| **v0.5.0** | piramida i suma powtórzeń, tabela % 1RM, przelicznik RIR i RPE, tętno całej serii treningów na jednej osi, raport z serii |
| do poprawienia | kroki na minutę na poziomach Technogym Climb 1000, gdy autor odczyta je z maszyny ([schody-przewyzszenie.md](schody-przewyzszenie.md)) |
| **v1.0.0** | wersja w przeglądarce sprawdzona na iPhonie (pierwsza wersja w 0.3.0) |
| później | krótki kod do przepisania i automatyczna synchronizacja z trenerem (serwer), kolejne narzędzia i techniki, publikacja w sklepach |
