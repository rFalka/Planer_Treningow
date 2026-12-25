# Planer Treningów

Aplikacja, która prowadzi przez trening rozpisany przez trenera: pokazuje
kolejne ćwiczenia, odlicza czas i przerwy, zapisuje wyniki serii. Napisana we
Flutterze (język Dart). Wydania zawierają paczki na Windows i Androida, a na
iPhone'a jest wersja w przeglądarce na GitHub Pages, którą dodaje się do ekranu
początkowego. Projekt ma też platformę iOS, ale ta wersja nie była jeszcze
budowana.

Wersja końcowa jest opisana w
[docs/docelowa-funkcjonalnosc.md](docs/docelowa-funkcjonalnosc.md).

## Co potrafi aplikacja

**Trening**

- przebieg treningu: ćwiczenia przesuwane w bok, od rozgrzewki do końca,
- odliczanie ćwiczeń na czas; przed startem idzie przygotowanie, żeby zdążyć
  wejść w pozycję (np. front lever, krzyż): domyślnie 10 s, od 0 do 60 s,
  zapamiętane osobno dla każdego ćwiczenia; ostatnie trzy sekundy, start
  i koniec mają różne dźwięki, a „Zacznij teraz” pomija przygotowanie,
- przerwa, która rusza sama po zapisaniu serii i zajmuje cały ekran: można ją
  przedłużyć, pominąć albo zwinąć do paska, a koniec sygnalizuje dźwięk
  i wibracja; osobna przerwa przy zmianie strony,
- superserie: po zapisaniu serii aplikacja prowadzi do drugiego ćwiczenia
  i z powrotem, aż skończą się serie; ćwiczenie z większą liczbą serii
  zawsze idzie pierwsze (A, B, A, B, A), a liczba serii może się różnić
  najwyżej o 1,
- pasek nad ćwiczeniem pokazuje bieżące ćwiczenie w kolorze odliczania,
- ćwiczenia jednostronne: każda strona ma osobny wynik; po pierwszej stronie
  od razu rusza przerwa na zmianę strony, a druga strona podpowiada wynik
  pierwszej; stronę początkową wybiera ćwiczący albo plan; strony mogą mieć
  różną liczbę serii, np. P: 3, L: 2: najpierw idą serie na obie strony,
  a dodatkowe na końcu, już jedną,
- serie rozgrzewkowe z ciężarem wyliczonym z ciężaru docelowego,
- zapis serii: powtórzenia, czas lub długości toru, do tego ciężar i RIR/SIR;
  serię można oznaczyć „Do upadku (AMRAP)”, a seria AMRAP z planu jest
  oznaczona od razu,
- uwagi trenera i objaśnienie tempa pod ikoną ⓘ,
- trening przerwany zamknięciem aplikacji można przy następnym starcie
  dokończyć, zakończyć albo porzucić,
- ekran nie gaśnie w trakcie treningu (można to wyłączyć w ustawieniach).

**Techniki specjalistyczne**

- dziewięć technik z menu „Specjalistyczne” w kreatorze, każda z zasadami
  pod ikoną ⓘ na ekranie treningu:
  - klaster: kilka mini-serii w jednej serii, np. `(2 + 2 + 2) powt.` z 30 s
    między nimi; dotknięcie po mini-serii samo uruchamia krótką przerwę,
    a wynik zapisuje się raz, po całym klastrze,
  - top set + back-off: ciężka seria, a po niej lżejsze, np.
    `1 × 3–5 powt. + 3 × 6–8 powt. −12%`; ciężar lżejszych liczy się
    z najcięższej serii tego dnia, a o podniesieniu ciężaru decyduje tylko
    ciężka seria,
  - piramida: coraz cięższe serie do top setu, a po nim lżejsze, wszystkie na
    jednym ekranie, np. 8 × 60%, 5 × 75%, 3 × 90%, top set 3–5, 6–8 × 90%,
    10–12 × 80%; każda seria ma swoje powtórzenia, procent i RIR; serie
    w drodze liczą się z planowanego top setu, a te po nim z tego, który
    naprawdę wyszedł,
  - suma powtórzeń, np. 30 w najwyżej 4 seriach: ile zrobić w jednej serii,
    decyduje ćwiczący, a pasek pokazuje, ile zostało; ciężar rośnie, gdy suma
    zmieściła się w limicie serii,
  - rest-pause / myo-reps: pierwsza część prawie do upadku, a po kilku
    oddechach mini-serie; można skończyć wcześniej, niż mówi plan,
  - drop set: aplikacja liczy ciężary zrzutów z pierwszego i zaokrągla je do
    skoku ćwiczenia,
  - powtórzenia na czas, np. 3 × 4–6 s w jednej serii, w izometrii
    i ekscentryce; serię prowadzi zegar, a na koniec poprawia się krótsze
    powtórzenia,
  - AMRAP na czas: przygotowanie jak w statyce, a potem jak najwięcej
    powtórzeń, zanim skończy się czas,
  - EMOM: nowa runda co minutę albo co wybrany czas, prowadzona przez zegar,
- historia pamięta każdą część serii, a „Poprzednio” i wykres „Wynik serii”
  pokazują całość; techniki poza top setem, piramidą i sumą powtórzeń nie
  wchodzą do szacunku 1RM ani do sygnałów asystenta, bo powtórzenia znaczą
  w nich co innego niż w zwykłej serii,
- w lżejszym tygodniu i w taperze technika ma mniej serii (a gdy seria jest
  jedna, ok. połowę jej części) przy tym samym ciężarze i RIR; z top setu
  zostaje co najmniej jedna ciężka i jedna lżejsza seria, z piramidy cała
  droga do top setu, a suma powtórzeń maleje razem z limitem serii,
- zasady, liczby na start i to, co mówią badania, opisuje
  [docs/techniki-specjalistyczne.md](docs/techniki-specjalistyczne.md).

**Plan na tygodnie**

- plan można podzielić na bloki, każdy z nazwą, liczbą tygodni i własnymi
  treningami; nowy blok zaczyna się jako kopia poprzedniego, a przycisk
  „Deload” dokłada lżejszy tydzień: ok. połowa serii i RIR o 2 wyższy,
- w bloku ćwiczenie może się zmieniać od wybranego tygodnia: liczba serii,
  powtórzenia i RIR, czas serii, technika albo protokół interwałów,
- ćwiczący wybiera poniedziałek, od którego zaczyna; bez wyboru początkiem
  jest tydzień pierwszego treningu z planu,
- zakładka Treningi pokazuje bieżący tydzień i blok, na górze dzisiejsze
  treningi, a zrobione z dopiskiem; każdy można zrobić dowolnego dnia,
- po tygodniu bez treningu aplikacja pyta, czy powtórzyć ten tydzień, czy
  iść dalej; po powtórzeniu reszta planu się przesuwa, razem z testem, chyba
  że test ma stałą datę,
- plan bez podziału działa jak dotąd.

**Trening wytrzymałościowy**

- protokół z rozgrzewką, częścią główną i rozchodzeniem; część główna to
  dowolne elementy po kolei, np. interwały, przerwa i ciągły wysiłek: ciągły
  wysiłek, równe interwały, piramida, serie interwałów, odcinki na dystans,
  zmienne tempo w interwale, narastający wysiłek, różne interwały i osobna
  przerwa,
- 15 gotowych protokołów z badań, np. norweskie 4 × 4, 30/15 w seriach,
  10-20-30, Tabata i marsz interwałowy; skąd są i co z nimi zrobiono, opisuje
  [docs/struktury-wytrzymalosci.md](docs/struktury-wytrzymalosci.md),
- sprzęt: bieżnia (prędkość i nachylenie), schody (poziom), AirBike i rower
  (moc), wioślarz i SkiErg (czas na 500 m) albo dowolny inny z samym RPE,
- odcinki zmieniają się same, a pod czasem i intensywnością bieżącego duży
  napis „Potem” zapowiada następny; trzy ostatnie sekundy, mocniejszy
  i lżejszy odcinek mają różne dźwięki; jest pauza, następny odcinek i odcinek
  od nowa, a odcinek na dystans kończy dotknięcie,
- intensywność jako strefa Z1–Z5, „tempo docelowe”, „na maksa”, RPE 1–10,
  procent tętna maksymalnego albo mocy progowej (FTP), dokładna prędkość, moc
  lub tempo; gdy ćwiczący poda tętno maksymalne albo granice stref z zegarka,
  przy strefie widać zakres, np. „Z2 · 114–133”, a gdy poda moc progową, przy
  procencie FTP widać waty,
- po protokole jeden wpis: prędkość z nachyleniem, poziom, moc albo czas na
  500 m oraz RPE 1–10; wszystko jest opcjonalne,
- lżejszy tydzień i taper skracają część główną mniej więcej o połowę przy
  tej samej intensywności,
- protokół biegnie dalej po zamknięciu aplikacji, a przerwany zapisuje się
  ze zrobionymi odcinkami,
- trening zrobiony samym zegarkiem też trafia do historii: przycisk „Mam ten
  trening w zegarku” w podglądzie treningu wczytuje plik `.fit`, a plan sam
  znajduje swoje miejsce na wykresie, także gdy zegarek ruszył w trakcie
  rozgrzewki albo stanął przed rozchodzeniem; można go przesunąć ręcznie,
  a ekran ostrzega, gdy protokół słabo pasuje; jeśli resztę treningu zrobiono
  tego dnia z aplikacją, wynik dopisuje się do tego samego wpisu.

**Tętno z zegarka**

- do treningu z protokołem można dołączyć oryginalny plik `.fit`, np.
  z Garmin Connect, także w archiwum ZIP: na podsumowaniu treningu, później
  w Postępach albo na podsumowaniu tygodnia,
- aplikacja zna godziny odcinków, więc sama dzieli zapis na interwały
  i przerwy; plik z innej pory albo bez tętna dostaje komunikat, co jest nie
  tak,
- podopieczny widzi wykres z zaznaczonymi interwałami oraz średnie
  i maksymalne tętno, a tętno idzie do trenera w cotygodniowym kodzie razem
  ze strefami; można to wyłączyć,
- plik dołączony po wysłaniu tygodnia znowu daje ten tydzień do wysłania,
- obie strony potrzebują do tego wersji 0.3.5; starsza u trenera pokaże wyniki
  bez tętna,
- trener ma pełną analizę (przy wynikach podopiecznego i własnych):
  - duży wykres ze strefami, na którym przeciągnięcie zaznacza fragment
    i podaje jego średnią, skrajne wartości i tempo zmiany; fragment można
    przybliżyć,
  - tabela interwałów: średnie, maksymalne, spadek po 60 s, najniższe
    w przerwie i czas powyżej 90% tętna maksymalnego, a pod nią interwały
    nałożone na siebie od wspólnego początku,
  - dryf tętna, czas w strefach i w strefie z planu, praca na jedno
    uderzenie serca, TRIMP i RPE razy minuty,
  - porównanie z innym treningiem tego samego protokołu, liczba przy liczbie
    i z nałożonym wykresem,
  - obciążenie kolejnych tygodni w widoku wytrzymałości,
- wzory, źródła i to, na ile można im wierzyć, opisuje
  [docs/analiza-tetna.md](docs/analiza-tetna.md).

**Postępy**

- przy każdej serii wynik tej samej serii z ostatniego treningu z tym samym
  zakresem powtórzeń („Poprzednio”), także gdy liczba serii była inna,
  a przy innym zakresie ostatni wynik z dopiskiem; lżejszy tydzień, taper
  i ulga po przerwie nie są punktem odniesienia dla zwykłego treningu,
- asystent progresji podpowiada ciężar i cel powtórzeń na dziś; od
  podpowiedzianego ciężaru liczy się też rozgrzewka:
  - przy zakresie powtórzeń (np. 8–12) podwójna progresja: po wszystkich
    seriach na górnej granicy z RIR nie niższym niż w planie ciężar rośnie
    o skok ustawiony przy ćwiczeniu, przy dużym zapasie o dwa skoki, a gdy
    skok byłby za duży na ten zakres (np. 2,5 kg przy lekkich wznosach),
    zostaje ten sam ciężar; poniżej górnej granicy ten sam ciężar i cel
    o powtórzenie wyższy; po dwóch treningach z rzędu poniżej dolnej
    granicy ciężar spada o skok,
  - przy wąskim zakresie z RIR (np. 4 powt. przy RIR 2) ciężar z szacunku
    1RM wybranego modelu, zaokrąglony w dół do skoku,
  - po przerwie (pełnej, nie lżejszym tygodniu) ciężary są niższe niż przed
    nią: 8–14 dni bez treningu to −5%, każdy kolejny tydzień przerwy dokłada
    2,5% (najwyżej 30%), a potem ulga maleje o 5% na tydzień, np. −17,5%,
    −12,5%, −7,5%, −2,5% i w piątym tygodniu pełne ciężary; procent liczy się
    od ciężarów sprzed przerwy, zaokrąglony w dół do skoku, progresja w tym
    czasie czeka, a nowa przerwa dodaje się do tego, co zostało; kto mimo
    ulgi weźmie pełny ciężar, kończy ją w tym ćwiczeniu,
  - po przerwie od 2 tygodni pierwszy tydzień ma też ok. 1/3 serii mniej
    (najmniej 2), oprócz planu od trenera,
  - tryb można wybrać przy ćwiczeniu w kreatorze, asystenta można wyłączyć
    w ustawieniach (zostaje wtedy ciężar z poprzedniego razu i prosty skok),
    a trener może wyłączyć podpowiedzi zmian w swoim planie, także u osób,
    którym go udostępni,
- korekta w trakcie treningu: gdy seria wyjdzie wyraźnie lżej albo ciężej
  niż w planie (po 1. serii różnica RIR co najmniej 1, potem co najmniej 2,
  albo powtórzenia poniżej zakresu), pod serią pojawia się przycisk, np.
  „Następna seria: 82,5 kg?”; ciężar liczy się z dzisiejszej serii
  i krzywej powtórzeń z historii, rośnie najwyżej o skok, a gdy zmiana byłaby
  mniejsza niż skok, przycisk zmienia cel powtórzeń; nic nie wpisuje się
  bez dotknięcia; w tygodniach z ulgą po przerwie może tylko obniżyć ciężar,
- sygnały na podsumowaniu po treningu: zastój (4 tygodnie bez wzrostu
  szacunku 1RM), spadek (dwa treningi z rzędu ponad 5% poniżej szacunku albo
  RIR stale niższy niż w planie), kalibracja RIR (serie do upadku pokazują,
  czy poprawka RIR pasuje, i pozwalają ją zmienić jednym przyciskiem)
  i powrót po przerwie; zastój i spadek pomijają ćwiczenia izolowane,
  lżejszy tydzień i tygodnie z ulgą po przerwie, a przy planie od trenera są
  „do omówienia z trenerem”,
- lżejszy tydzień (deload) na 7 dni, z przycisku pod zastojem lub spadkiem
  albo z ustawień: serie mniej więcej o połowę (najmniej 2), RIR o 2 wyżej
  (pierwsza wartość z planu i ostatnie, np. 2-2-2-1-1 → 4-3-3), powtórzenia
  bez zmian, bez serii do upadku i bez ćwiczeń izolowanych; ciężar z szacunku
  1RM na wyższy RIR; plany od trenera zostają bez zmian,
- każdego asystenta (podpowiedź ciężaru, korekta w trakcie, sygnały)
  włącza się i wyłącza osobno w ustawieniach,
- daty testu w planie (kilka dat, przy każdej ćwiczenia z rodzajem testu:
  1RM, xRM, np. 3RM, maks. powtórzeń z masą ciała albo AMRAP na ciężarze
  w kg lub % 1RM) i taper do wyboru przez trenera: 7 albo 14 dni wbudowane
  w aplikację albo własny w planie; taper nie zależy od przełącznika
  asystenta,
- wbudowany taper według przeglądu badań: serie od razu mniej więcej
  o połowę (najmniej 2), te same powtórzenia i RIR, bez izolacji, seria do
  upadku zmienia się w RIR 1; ostatnie 2 dni przed testem najlepiej wolne,
  a trening zaczęty wtedy ma najwyżej 2 serie z RIR o 2 wyższym,
- karta testu na liście treningów: ile dni zostało, co robi taper,
  prognoza każdego ćwiczenia na dzień testu z przedziałem 80% i kierunkiem
  z ostatnich 3 tygodni (zmiany do ok. 4% to szum), a od ostatnich dni
  przycisk „Rozpocznij test”; ta sama prognoza na ekranie ćwiczenia
  w Postępach,
- dzień testu jako trening: rozgrzewka z planu, rozgrzewka do pierwszego
  podejścia liczona od jego ciężaru, trzy podejścia na ok. 91%, 96% i 100%
  prognozy (tak otwierają trójboiści na zawodach) z przyciskiem następnego
  podejścia, który uwzględnia wpisany RIR, a w maks. powtórzeń i AMRAP jedna
  seria do upadku z zakresem z prognozy,
- zakładka Postępy: ukończone treningi, lista ćwiczeń i masa ciała; każde
  ćwiczenie ma wykres największego ciężaru albo szacowanego 1RM i listę
  treningów,
- dwa modele 1RM do wyboru w ustawieniach: klasyczny (wzór Epleya
  z doliczonym RIR, z najlepszej serii) i eksperymentalny (osobista krzywa
  powtórzeń dla każdego ćwiczenia, siła śledzona w czasie filtrem Kalmana,
  przedział 80% jako pasmo na wykresie, poprawka RIR +1 do zmiany
  w ustawieniach); podstawy z badań i symulacji opisuje dokument „Model 1RM
  i asystent progresji: przegląd badań i propozycja”,
- porównanie trafności obu modeli na własnej historii: przed każdym
  treningiem z wpisanym RIR model przewiduje, ile powtórzeń z RIR wyjdzie
  przy użytym ciężarze; średni błąd w powtórzeniach dla ćwiczenia i dla
  wszystkich ćwiczeń razem,
- ćwiczenia z masą ciała (podciąganie, dipy): trening z takim ćwiczeniem
  zaczyna się od wpisania masy ciała (podpowiada się ostatnia), wpisuje się
  samo obciążenie, a największy ciężar i 1RM liczą się z masą ciała; procenty
  rozgrzewki liczą się od masy ciała z obciążeniem, a seria poniżej masy
  ciała to „masa ciała”,
- najechanie albo dotknięcie punktu wykresu pokazuje datę i dokładną wartość,
- wytrzymałość (gdy jest co pokazać): minuty w tygodniu z podziałem na
  intensywne i Z1–Z2, dystans i przewyższenie na każdym sprzęcie oraz wykres
  prędkości, poziomu, mocy albo tempa każdego protokołu z zapisem interwałów
  przy treningu,
- przewyższenie na bieżni liczy się z nachylenia, a na schodach z kroków na
  minutę albo w przybliżeniu z poziomu wybranej maszyny, np. Technogym Excite
  Climb 1000 ([dane i źródła](docs/schody-przewyzszenie.md)),
- usuwanie treningu z historii po potwierdzeniu.

**Udostępnianie planów**

- własny plan ma w menu „Udostępnij”: aplikacja przygotowuje wiadomość
  z kodem planu i podpisem trenera do skopiowania albo wysłania
  (na telefonie systemowym „Wyślij…”),
- podopieczny wybiera „Wklej kod” (albo „Mam kod od trenera”), wkleja
  całą wiadomość, widzi podgląd i dodaje plan; kod działa także złamany
  przez komunikator na wiersze, a ucięty daje czytelny komunikat,
- plan od trenera nie ma edycji; nowsza wersja z kolejnego kodu zastępuje
  poprzednią (historia zostaje), a do własnych zmian służy „Zrób własną
  kopię”,
- kod nie potrzebuje serwera: to plan skompresowany zlibem i zapisany
  w base64url, z sumą kontrolną,
- plan z tygodniami albo treningiem wytrzymałościowym wymaga u podopiecznego
  wersji 0.3.4, z techniką specjalistyczną, top setem albo różną liczbą
  serii na stronę wersji 0.3.7, z nowymi elementami i miarami intensywności
  albo stałym ciężarem serii rozgrzewkowej wersji 0.4.0, a z piramidą albo
  sumą powtórzeń wersji 0.5.0; starsza powie, że kod pochodzi z nowszej wersji
  aplikacji; tak samo działa kod wyników u trenera.

**Wyniki dla trenera**

- podopieczny wysyła wyniki raz w tygodniu wiadomością z kodem, tak jak
  trener wysyła plan, też bez serwera; idą tylko treningi z planów tego
  trenera, nigdy własne,
- tydzień jest gotowy po ostatnim treningu, który przewiduje plan, a gdy
  podopieczny go nie zrobi, po dniu, na który był przewidziany; przycisk
  „Podsumuj i wyślij” jest wtedy na podsumowaniu treningu i zostaje
  w zakładce Treningi, dopóki wyniki nie pójdą,
- podsumowanie tygodnia przed wysłaniem: zrobione treningi z komentarzami
  i opuszczone z powodem do wyboru (choroba, brak czasu, zmęczenie albo
  własny); jedno i drugie jest opcjonalne,
- komentarz można dopisać od razu po treningu albo dopiero w podsumowaniu
  tygodnia, do którego i tak przechodzi; widać go też w Postępach,
- wiadomość obejmuje wszystko, czego trener jeszcze nie dostał, więc
  zapomniany tydzień nie przepada; „Wyślij wyniki trenerowi” w menu planu
  działa też przed końcem tygodnia i pozwala wysłać starsze tygodnie jeszcze
  raz,
- masa ciała idzie dopiero po włączeniu osobnego przełącznika, dołączone
  tętno do jego wyłączenia, a przypomnienie co tydzień można wyłączyć; po
  4 tygodniach bez treningu aplikacja przestaje pytać sama,
- trener wkleja wiadomość w „Wklej kod” (rozpoznaje plan i wyniki) i ma
  zakładkę Podopieczni: tygodnie z obecnością, komentarzami i powodami,
  ćwiczenia z tymi samymi wykresami i szacunkiem 1RM co własne Postępy,
  wytrzymałość oraz masę ciała, jeśli podopieczny ją wysyła; zakładkę włącza
  się w ustawieniach, a po pierwszych wklejonych wynikach włącza się sama,
- ta sama wiadomość wklejona drugi raz niczego nie dubluje, a gdy wyniki
  przychodzą z nowego telefonu, trener wybiera, czy to ta sama osoba,
- kod nie jest szyfrowany: kto ma wiadomość, może odczytać wyniki, więc
  wysyła się ją tylko trenerowi.

**Narzędzia**

- kalkulator 1RM z ciężaru, powtórzeń i RIR, z tabelą ciężarów na 1–10
  powtórzeń; w trybie z masą ciała tabela podaje obciążenie,
- tabela % 1RM w dwóch widokach: ile powtórzeń robi się z danym procentem,
  razem z zakresem z badań na 7289 osobach, i jaki procent odpowiada
  powtórzeniom z zapasem (RIR albo RPE); z podanym 1RM także w kilogramach,
- przelicznik RIR ↔ RPE całego zapisu z planu, np. `7-8-9` na `3-2-1`,
  z opisem skali; skąd są liczby w obu narzędziach, mówi
  [docs/tabela-procentow.md](docs/tabela-procentow.md),
- kalkulator talerzy: jakie talerze założyć na stronę dla sztangi 10, 15, 20
  (domyślnie) albo 25 kg, z rysunkiem sztangi; można odznaczyć talerze,
  których nie ma na siłowni, a ciężar niemożliwy do złożenia dostaje
  najbliższy lżejszy i cięższy,
- minutnik interwałów: praca, przerwa i liczba rund z tymi samymi dźwiękami
  co w treningu, bez planu i bez zapisu w historii,
- analiza dowolnego pliku `.fit` z zegarka albo licznika, bez planu i bez
  zapisywania; plik zostaje na urządzeniu:
  - tętno, tempo, moc, kadencja, technika biegu, oddechy i wysokość na
    wykresach ze wspólnym kursorem, zaznaczaniem i przybliżaniem,
  - interwały znalezione przez program; można je dodawać i usuwać na
    wykresie,
  - narzucony schemat: gotowy (np. norweski 4 × 4), z planu albo własny,
    ułożony z tych samych komórek co w kreatorze i zapisany w ustawieniach;
    dzieli cały trening na rozgrzewkę, wysiłek, przerwy i rozchodzenie, więc
    treningi tego samego typu dzielą się tak samo,
  - tabela interwałów z pracą, tętnem, przerwami, oddechem i techniką oraz
    cała analiza tętna z treningów z aplikacji; do tego tętno na końcu
    interwału, czas do 90% maksymalnego i spadek po 2 min; strefy z zegarka,
    własne albo podopiecznego,
  - tętno względem pracy: ile drogi, energii albo wysokości przypada na jedno
    uderzenie serca i jak to się zmienia w trakcie; w wysiłku od 40 min także
    od kiedy ta sama praca kosztuje więcej,
  - szacowany VO2max z wysiłku na schodach, z podanym błędem,
  - wędrówki: podejścia, zejścia, płasko i postoje z czasem, tętnem i metrami
    na godzinę, a podobne podejścia obok siebie,
  - ostrzeżenia, gdy pomiarowi tętna nie można ufać: pas i nadgarstek się nie
    zgadzają, tętno złapało rytm kroków, brakuje pomiaru albo maksymalne
    w strefach jest za niskie,
  - najlepsze odcinki (najwyższe średnie od 1 min do 2 h, najszybsze
    kilometry), moc znormalizowana i praca,
  - trasa jako sam kształt bez mapy, profil, przewyższenie, nachylenie i tempo
    przeliczone na płaski teren,
  - korekta zapisu: przycięcie, usunięcie skoków tętna i poprawka kroków,
    które zegarek na schodach policzył podwójnie; każdą da się cofnąć,
  - porównanie dwóch plików: nałożone wykresy, interwał po interwale, części
    treningu, tabela różnic i wniosek o tętnie przy tej samej pracy,
  - seria: kilka plików naraz albo archiwum ZIP z wieloma treningami; tętno
    przy tej samej pracy i dziewięć innych wskaźników w czasie, z zaznaczeniem,
    która zmiana jest większa niż zwykłe wahania z dnia na dzień,
  - tętno całej serii na jednej osi, z pierwszymi interwałami w tym samym
    miejscu, albo średni interwał z każdego treningu; dotknięcie treningu
    w legendzie go wyróżnia,
  - raport dla podopiecznego z jednego treningu albo z całej serii, jako obraz
    albo wiadomość, z komentarzem trenera i częściami do wyboru; trasy w nim
    nie ma,
  - wzory i sprawdzenie na prawdziwych plikach opisuje
    [docs/analiza-fit.md](docs/analiza-fit.md), a badania, na których stoją,
    [docs/tetno-przeglad-badan.md](docs/tetno-przeglad-badan.md).

**Dane**

- kopia zapasowa planów, historii i podopiecznych w jednym pliku; wczytanie
  kopii tylko dodaje to, czego brakuje, niczego nie zmienia ani nie usuwa,
- jeden uszkodzony plik nie blokuje pozostałych: aplikacja mówi, ilu wpisów
  nie da się odczytać, i usuwa je dopiero na życzenie.

**Wygląd**

- cztery motywy (jasny, piaskowy, grafitowy, czarny) albo dopasowanie do
  ustawienia systemu,
- paleta 18 kolorów, osobno dla przycisków i dla odliczania.

**Język**

- polski i angielski: na początku język telefonu (na telefonie w innym języku
  angielski), a w ustawieniach można go wybrać na stałe; zmiana działa od
  razu, bez zamykania otwartych ekranów,
- po angielsku liczby mają kropkę, a daty nazwę miesiąca; plan wysłany
  w jednym języku można dodać w aplikacji ustawionej na drugi.

**Kreator**

- własne plany, treningi i ćwiczenia: dodawanie, zmiana, kolejność, powielanie,
  usuwanie (także wszystkich ćwiczeń naraz) z możliwością cofnięcia,
- zapis taki jak w planach PDF: `8-10`, `20x1`, `2-2-1`, `3 min`; seria do
  upadku to `A` w RIR, np. `2-2-A`,
- serie rozgrzewkowe dodawane przyciskiem, każda w wierszu z dwiema
  komórkami: powtórzenia i ciężar (% ciężaru docelowego, stałe kilogramy,
  sama sztanga albo masa ciała); kolejność zmienia się przez przytrzymanie
  i przesunięcie,
- przełącznik „Izolowane” (np. wznosy bokiem): takie ćwiczenia lżejszy
  tydzień i taper pomijają, a sygnały zastoju i spadku ich nie oceniają,
- dzień tygodnia przy treningu (opcjonalny): po nim aplikacja poznaje, kiedy
  tydzień jest gotowy do wysłania; niczego nie blokuje, trening można zrobić
  innego dnia, a bez podanych dni tydzień kończy się po wszystkich
  treningach albo w niedzielę,
- daty testu pod listą treningów planu: dzień, taper (7 dni, 14 dni,
  własny) i ćwiczenia z rodzajem testu; zmiana nazwy ćwiczenia w planie
  zmienia ją też w teście,
- superserie: osobny przycisk, wspólna ramka na liście, łączenie gotowych
  ćwiczeń i rozłączanie,
- menu „Specjalistyczne”: dziewięć technik, każda z własnymi polami, zasadami
  nad nimi i przykładem na start; w piramidzie każda seria to wiersz
  z powtórzeniami, procentem i RIR,
- strona, od której zaczyna się każdą serię ćwiczenia jednostronnego,
  i liczba serii osobno na każdą stronę, także dopiero od wybranego tygodnia,
- skok ciężaru ćwiczenia, np. 1,25 kg w podciąganiu (domyślnie 2,5 kg),
- tryb asystenta progresji przy ćwiczeniu z ciężarem (automatycznie,
  podwójna progresja, ciężar do RIR) i przełącznik podpowiedzi asystenta dla
  całego planu,
- przełącznik „Z masą ciała” dla podciągania, dipów i podobnych ćwiczeń,
- bloki planu z liczbą tygodni, zmiany ćwiczenia w kolejnych tygodniach
  i deload jednym przyciskiem; test można przypiąć do tygodnia planu albo do
  stałej daty,
- trening wytrzymałościowy z komórek, w trzech częściach: rozgrzewka, część
  główna i rozchodzenie; każdy element dodaje przycisk, a jego liczby,
  jednostki i intensywność mają osobne komórki; elementy i odcinki w nich
  przestawia się przez przytrzymanie, powiela i usuwa z cofnięciem, a pasek
  na dole pokazuje cały trening i jego czas,
- pasek tygodni nad częścią główną: zmiana komórek w wybranym tygodniu
  przechodzi też na dalsze,
- wklejanie z PDF całej tabeli rozgrzewki, serii rozgrzewkowych, uwag
  i protokołu interwałów razem ze sprzętem, nachyleniem i tygodniami; tekst
  od razu rozchodzi się po komórkach,
- podpowiedzi ćwiczeń użytych w innych planach i kopiowanie rozgrzewki,
- przykładowy plan, który można skopiować i zmienić.

W przeglądarce (wersja na iPhone'a):

- te same ekrany i dane co na Androidzie, zapisane w bazie IndexedDB
  przeglądarki; gdy Safari zerwie połączenie z bazą, aplikacja otwiera ją od
  nowa, a gdy i to się nie uda, serie trwającego treningu trafiają do
  pamięci zapasowej i wracają po ponownym otwarciu,
- praca bez internetu po pierwszym otwarciu (service worker z plikami
  aplikacji); nowa wersja pobiera się w tle i działa od następnego otwarcia,
- ekran nie gaśnie w trakcie treningu (Screen Wake Lock),
- dźwięk na koniec odliczania (Web Audio), wibracja tam, gdzie przeglądarka
  ją ma,
- kopia zapasowa przez okno „Udostępnij” na telefonie (np. „Zachowaj
  w Plikach”) albo jako pobrany plik na komputerze; ta sama kopia wczytuje
  się na Androidzie i w przeglądarce,
- kod planu, kod wyników i raport z pliku `.fit` przez okno „Udostępnij”,
  a na komputerze przez schowek albo pobrany plik,
- wskazówka w Safari, jak dodać Planer do ekranu początkowego.

Jeszcze nie ma krótkiego kodu do przepisania, bo wymagałby serwera.

## Uruchomienie gotowej paczki

Paczki są w zakładce **Releases** repozytorium.

| Platforma | Plik | Jak uruchomić |
|---|---|---|
| Windows 10/11 (64-bit) | `PlanerTreningow-vX.Y.Z-windows-x64.zip` | rozpakuj całe archiwum i uruchom `planer_treningow.exe` |
| Android 7.0 lub nowszy | `PlanerTreningow-vX.Y.Z-android.apk` | pobierz na telefon, otwórz i zezwól na instalację z tego źródła |
| iPhone, iOS 16.4 lub nowszy | strona `https://<konto>.github.io/Planer_Treningow/` | otwórz w Safari, potem **Udostępnij → Do ekranu początkowego** |

Program nie jest podpisany certyfikatem, więc Windows może pokazać okno
SmartScreen. Wybierz wtedy **Więcej informacji → Uruchom mimo to**.

### iPhone: wersja w przeglądarce

Planer dodany do ekranu początkowego otwiera się na całym ekranie, bez paska
Safari, i działa bez internetu. Dane leżą tylko w tej przeglądarce na tym
telefonie, więc warto robić kopię zapasową (**Ustawienia → Kopia zapasowa**).
Otwierany jako zwykła strona w Safari, Planer może stracić dane, gdy Safari
używa się przez 7 dni bez otwierania tej strony; aplikacja z ekranu
początkowego liczy tylko dni, w które się jej używa.

Ograniczenia iPhone'a w porównaniu z Androidem:

- brak wibracji (Safari jej nie obsługuje),
- dźwięk końca przerwy gra tylko przy wyłączonym wyciszeniu telefonu i tylko
  wtedy, gdy Planer jest na ekranie; po powrocie do zablokowanego telefonu
  odliczanie pokazuje właściwy czas, ale sygnał już nie zagra,
- niewygaszanie ekranu działa od iOS 16.4, a w aplikacji z ekranu
  początkowego od iOS 18.4.

Paczki na Androida od wersji 0.1.5 mają stały podpis, więc nową wersję
instaluje się na starą i dane zostają. Wersję 0.1.4 lub starszą trzeba
odinstalować przed pierwszą instalacją wersji 0.1.5.

## Budowanie i testy

Potrzebny jest [Flutter](https://docs.flutter.dev/get-started/install) 3.50.3.
Do wersji na Windows dodatkowo Visual Studio ze składnikiem „Programowanie
aplikacji klasycznych w języku C++”, a do wersji na Androida Android SDK.

```sh
flutter pub get               # pobranie zależności
flutter run -d windows        # uruchomienie na komputerze
flutter run -d chrome         # uruchomienie w przeglądarce
flutter test                  # wszystkie testy
flutter test --platform chrome test/browser   # testy funkcji przeglądarki
flutter build windows         # program w build/windows/x64/runner/Release
flutter build apk             # aplikacja na Androida
```

Wersja w przeglądarce, tak jak buduje ją pipeline:

```sh
flutter build web --base-href /Planer_Treningow/ --no-web-resources-cdn --web-content-hash
dart run tool/service_worker.dart build/web   # sw.js: praca bez internetu
```

## Pipeline'y

| Plik | Kiedy się uruchamia | Co robi |
|---|---|---|
| [test.yml](.github/workflows/test.yml) | push na `main` | analiza, testy, próbne paczki |
| [release.yml](.github/workflows/release.yml) | tag `vX.Y.Z` | to samo, a potem wydanie w GitHub Releases i strona na GitHub Pages |
| [build.yml](.github/workflows/build.yml) | wywoływany przez oba powyższe | wspólne kroki budowania |

Wydanie nowej wersji:

```sh
git tag vX.Y.Z
git push origin vX.Y.Z
```

Numer wersji w nazwie paczki i w aplikacji pochodzi z tagu.

Gdy przebieg padnie na pobieraniu narzędzi (np. błąd 429 Too Many Requests
z serwerów Maven), wystarczy na stronie przebiegu wybrać **Re-run jobs →
Re-run failed jobs**. Budowanie na Androida samo ponawia się do trzech razy,
a pobrane narzędzia Gradle zostają w pamięci podręcznej GitHuba.

### GitHub Pages: jednorazowe włączenie

Pipeline wydania publikuje wersję w przeglądarce, ale GitHub wymaga dwóch
ustawień, które może zmienić tylko administrator repozytorium:

1. **Settings → Pages → Build and deployment → Source: GitHub Actions**.
2. **Settings → Environments → github-pages → Deployment branches and tags →
   Add deployment branch or tag rule**: rodzaj **Tag**, wzorzec `v*`.
   Bez tej reguły GitHub pozwala publikować stronę tylko z gałęzi `main`,
   a wydanie powstaje z tagu.

Strona ma adres `https://<konto>.github.io/<repozytorium>/`. Gdy Pages nie
są włączone, zadanie „Strona na GitHub Pages” kończy się błędem, ale paczki
na Windows i Androida i tak trafiają do wydania. Po włączeniu wystarczy na
stronie przebiegu wybrać **Re-run failed jobs**.

### Podpis Androida

Android instaluje aktualizację tylko wtedy, gdy ma ten sam podpis co
zainstalowana wersja. Klucz podpisu nie trafia do repozytorium: leży
w sekretach GitHuba (**Settings → Secrets and variables → Actions**).

| Sekret | Zawartość |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | plik klucza `planer.p12` zapisany jako base64 |
| `ANDROID_KEYSTORE_PASSWORD` | hasło do klucza |

Klucz tworzy się raz, np. w Git Bash na Windows, poza katalogiem projektu:

```sh
openssl rand -base64 24 > haslo.txt
MSYS_NO_PATHCONV=1 openssl req -x509 -newkey rsa:4096 -nodes -keyout klucz.pem -out certyfikat.pem -days 10000 -subj "/CN=Jan Kubasiak"
openssl pkcs12 -export -inkey klucz.pem -in certyfikat.pem -name planer -out planer.p12 -passout file:haslo.txt
rm klucz.pem certyfikat.pem
```

Wartości sekretów kopiuje się do schowka i wkleja na GitHubie:

```sh
base64 -w0 planer.p12 | clip
tr -d '\r\n' < haslo.txt | clip
```

Na Windows `openssl` kończy wiersz w `haslo.txt` znakami `\r\n`, a samo
hasło klucza ich nie zawiera, więc trzeba usunąć oba. Pipeline sprawdza
hasło zaraz po wczytaniu klucza i zgłasza błąd, zanim zacznie budować.

Bez sekretów pipeline na `main` podpisuje paczkę kluczem testowym, a wydanie
kończy się błędem. Utrata klucza oznacza, że następną wersję trzeba będzie
zainstalować po odinstalowaniu starej.

## Budowa kodu

| Katalog | Zawartość |
|---|---|
| `lib/domain/` | zasady treningu w czystym Darcie, bez zależności od Fluttera |
| `lib/domain/set_pattern/` | układy serii, w których ciężar liczy się z najcięższej: back-off i piramida |
| `lib/domain/technique/` | techniki specjalistyczne: z czego składa się seria klastra, rest-pause, drop setu, EMOM i pozostałych |
| `lib/domain/recording/` | analiza zapisu z zegarka: szukanie interwałów i narzucony schemat, wydajność, teren, niepewny pomiar, porównanie dwóch plików i seria treningów |
| `lib/data/` | odczyt i zapis planów, historii, podopiecznych, ustawień i kopii zapasowej w JSON oraz kody do wysyłania: w plikach na Androidzie i Windows, w bazie IndexedDB w przeglądarce; odczyt plików `.fit` |
| `lib/ui/` | ekrany i widżety |
| `lib/ui/editor/` | kreator planów |
| `lib/ui/protocol/` | komórki i karty, z których układa się protokół, wspólne dla kreatora i schematu w analizie pliku |
| `lib/ui/recording/` | narzędzie do analizy plików `.fit`, porównanie, seria i raport |
| `web/` | strona wersji w przeglądarce: `index.html`, manifest, ikony |
| `tool/` | `service_worker.dart`, który po budowaniu tworzy `sw.js` |
| `assets/plans/` | przykładowy plan |
| `assets/fonts/` | krój Inter na licencji SIL Open Font License |
| `test/` | testy w takim samym układzie katalogów |

### Diagram klas

```mermaid
classDiagram
    direction TB

    class TrainingPlan {
        +String id
        +String name
        +List~PlanBlock~ blocks
        +PlanSchedule schedule
        +PlanSource source
        +bool hasWeeks
        +int weekCount
        +bool isFromTrainer
        +bool assistantEnabled
        +List~TestDay~ tests
        +stageAt(now) PlanStage
        +weekAt(now) PlanWeek
        +workoutsAt(now) List~Workout~
        +startingIn(week, now) TrainingPlan
        +startedBy(history, now) TrainingPlan
        +nextTestAt(now) TestDay
        +taperPhaseAt(now) TaperPhase
        +originOf(workoutName, now) WorkoutOrigin
        +sessionsIn(week) List~PlannedSession~
        +testableNamed(name) Exercise
        +copyWith() TrainingPlan
        +ownCopy(id, name) TrainingPlan
        +receivedFrom(source, id) TrainingPlan
        +withBlock(index, block) TrainingPlan
        +withWorkout(blockIndex, index, workout) TrainingPlan
    }
    class PlanBlock {
        +String name
        +int weeks
        +bool isDeload
        +List~Workout~ workouts
        +List~BlockTest~ tests
        +workoutsIn(week) List~Workout~
        +next() PlanBlock
        +deload() PlanBlock
    }
    class PlanWeek {
        +int number
        +PlanBlock block
        +int weekInBlock
        +List~Workout~ workouts
    }
    class PlanSchedule {
        +TrainingWeek start
        +Set~TrainingWeek~ repeated
        +Set~TrainingWeek~ passed
        +numberIn(week) int
        +weekOf(number) TrainingWeek
    }
    class IdleWeeks {
        +List~TrainingWeek~ weeks
        +int shift
        +of(plan, history, now)$ IdleWeeks
        +repeat() TrainingPlan
        +moveOn() TrainingPlan
    }
    class WeekChange {
        +int fromWeek
        +int sets
        +SideSets sideSets
        +IntRange range
        +Duration duration
        +List~int~ reserveTargets
        +List~ProtocolPart~ intervals
        +Technique technique
        +SetPattern pattern
        +int total
        +Set~GoalPart~ goalParts
        +describe(measure) String
    }
    class TestDay {
        +DateTime date
        +TaperMode taper
        +List~TestedExercise~ exercises
        +daysUntil(now) int
        +phaseAt(now) TaperPhase
        +exerciseNamed(name) TestedExercise
        +withRenamed(from, to) TestDay
    }
    class TestedExercise {
        +String name
        +TestKind kind
        +int reps
        +TestLoad load
        +bool hasAttempts
        +String label
    }
    class TestKind {
        <<enumeration>>
        oneRepMax
        repMax
        maxReps
        amrap
    }
    class TaperPhase {
        <<enumeration>>
        taper
        finalDays
        testDay
    }
    class Taper {
        <<utility>>
        +apply(workout, phase)$ Workout
        +taper(exercise)$ Exercise
        +light(exercise)$ Exercise
    }
    class WorkoutVariant {
        <<enumeration>>
        lighter
        taper
        finalDays
        test
        +bool isReduced
    }
    class StrengthForecast {
        +OneRepMaxEstimate estimate
        +StrengthState state
        +double recentChange
        +TrendDirection direction
    }
    class TestPrediction {
        +double value
        +double low
        +double high
        +bool isReps
        +String valueText
        +of(test, forecast, usesBodyweight, bodyKg)$ TestPrediction
    }
    class Attempts {
        <<utility>>
        +planned(index, targetKg, stepKg)$ double
        +updatedTarget(targetKg, loadKg, result, reps, curve)$ double
        +next(index, targetKg, previousKg, result, reps, stepKg)$ double
    }
    class AttemptCorrector {
        +double targetKg
        +StrengthState curve
        +after(exercise, today, nextIndex) SetCorrection
    }
    class TestWorkout {
        <<utility>>
        +build(test, plan, predictions)$ Workout
    }
    class PlanSource {
        +String originId
        +DateTime sharedAt
        +String author
    }
    class PlanImport {
        +TrainingPlan plan
        +TrainingPlan existing
        +PlanImportKind kind
        +of(shared, ownPlans, newId)$ PlanImport
    }
    class Workout {
        +String name
        +Weekday day
        +List~WorkoutStep~ steps
        +int workingSets
        +bool canStart
        +exercisesIn(phase) List~Exercise~
        +withExercises(phase, exercises) Workout
        +blockAt(stepIndex) BlockRange
    }
    class WorkoutStep {
        +WorkoutPhase phase
        +Exercise exercise
        +bool recordsResults
    }
    class Exercise {
        <<sealed>>
        +String name
        +int sets
        +SideSets sideSets
        +Duration rest
        +Duration sideRest
        +bool perSide
        +Side startSide
        +String group
        +List~int~ reserveTargets
        +Set~int~ amrapSets
        +bool isIsolation
        +String reserveText
        +List~WeekChange~ changes
        +bool canBeGrouped
        +String prescription
        +Measure measure*
        +String goal*
        +int suggestedValue*
        +String pace
        +Duration countdown
        +RampUp rampUp
        +String target
        +double weightStepKg
        +bool usesBodyweight
        +int goalMax*
        +String techniqueName
        +bool isTestable
        +int plannedResults
        +setsOn(side) int
        +targetFor(index) String
        +isComplete(results) bool
        +loadAfter(today, index, targetKg, side, bodyWeightKg) double
        +leadsProgress(index) bool
        +reachedTop(result) bool
        +hasSameGoalAs(other) bool
        +reserveForSet(index) int
        +isAmrapSet(index) bool
        +checkResult(result)
        +copyWith(sets, reserveTargets, amrapSets, group)* Exercise
        +changedBy(change) Exercise
        -changed(change)* Exercise
        +inWeek(week) Exercise
        +withGroup(group) Exercise
    }
    class SideSets {
        +int left
        +int right
        +Side busier
        +int most
        +int shared
        +of(side) int
        +map(change) SideSets
    }
    class ExerciseBlocks {
        <<extension>>
        +blockAt(index) BlockRange
        +withBlockNamed(block, name) List~Exercise~
        +joinedWithNext(index, name) List~Exercise~
        +takenOutOfBlock(index) List~Exercise~
        +withBlockMovedUp(block) List~Exercise~
        +withMovedAmongBlocks(from, to) List~Exercise~
    }
    class StrengthExercise {
        +IntRange reps
        +Tempo tempo
        +SetPattern pattern
        +placeOf(index) SetPlace
        +repsFor(index) IntRange
    }
    class RepTotalExercise {
        +int total
        +Tempo tempo
        +remaining(results, side) int
        +suggestNext(results, side, previous) int
    }
    class SetPattern {
        <<sealed>>
        +String name*
        +String rules*
        +int setCount
        +layout(sets, topReps)* List~PlacedSet~
        +describe(sets, topReps)* List~String~
        +withSets(sets) SetPattern
        +withReserve(change) SetPattern
        +isComparableWith(other)* bool
    }
    class PatternSet {
        +IntRange reps
        +double share
        +int reserve
        +bool isAmrap
        +loadFrom(topKg, stepKg, bodyKg) double
    }
    class BackOff {
        +int topSets
        +IntRange reps
        +double reduction
    }
    class Pyramid {
        +List~PatternSet~ before
        +int topReserve
        +bool isTopAmrap
        +List~PatternSet~ after
    }
    class PyramidDraft {
        +read() Pyramid
    }
    class SpecialExercise {
        +Technique technique
    }
    class Technique {
        <<sealed>>
        +String name*
        +String rules*
        +String goal*
        +List~int~ plannedParts*
        +Measure measure
        +Duration countdown
        +bool hasReserve
        +bool canBeGrouped
        +partName(index)* String
        +isFull(result)* bool
        +Technique halved*
    }
    class PausedTechnique {
        <<sealed>>
        +Duration pause*
        +partGoal(index)* String
    }
    class ClockedTechnique {
        <<sealed>>
        +String partGoal*
        +protocolAfter(preparation)* EnduranceProtocol
    }
    class Cluster {
        +List~int~ reps
    }
    class RestPause {
        +IntRange reps
        +int miniSets
        +IntRange miniReps
    }
    class TimedReps {
        +int count
        +IntRange seconds
    }
    class Emom {
        +int reps
        +int rounds
        +Duration interval
    }
    class DropSet {
        +IntRange reps
        +int drops
        +double reduction
        +weightsFrom(firstKg, stepKg, bodyKg) List~double~
    }
    class TimedAmrap {
        +Duration time
    }
    class TimedExercise {
        +Duration duration
    }
    class DistanceExercise {
        +IntRange lengths
        +int lengthMeters
    }
    class EnduranceExercise {
        +EnduranceEquipment equipment
        +double incline
        +EnduranceProtocol protocol
        +EnduranceExercise halved
    }
    class EnduranceProtocol {
        +List~ProtocolPart~ warmUp
        +List~ProtocolPart~ main
        +List~ProtocolPart~ coolDown
        +List~ProtocolStep~ steps
        +Duration time
        +EnduranceProtocol halved
        +String summary
    }
    class ProtocolPart {
        <<sealed>>
        +int count
        +ProtocolPart halved
        +steps(role, firstInterval)* Iterable~ProtocolStep~
        +notation(language, isMain)* String
    }
    class RepeatedPart {
        <<sealed>>
        +int repeats
        +int rounds
        +Segment recovery
        +Segment roundRecovery
    }
    class IntervalPart {
        +List~SegmentLength~ lengths
        +Intensity intensity
    }
    class SequencePart {
        +List~Stage~ stages
    }
    class Stage {
        +SegmentLength length
        +Intensity intensity
        +bool isRest
    }
    class RestPart {
        +SegmentLength length
        +Intensity intensity
    }
    class ProtocolTemplate {
        +String name
        +List~ProtocolPart~ parts
        +String hint
        +List~ProtocolTemplate~ layouts$
        +List~ProtocolTemplate~ studied$
    }
    class SegmentLength {
        +Duration duration
        +int meters
        +bool isTimed
    }
    class ProtocolStep {
        +StepRole role
        +SegmentLength length
        +Intensity intensity
        +int interval
        +int level
        +bool isHard
        +continues(previous) bool
    }
    class Intensity {
        <<sealed>>
        +int level
        +notation(language)* String
    }
    class ZoneIntensity {
        +int zone
    }
    class TargetIntensity
    class AllOutIntensity
    class HeartRateIntensity {
        +int percent
    }
    class PerceivedIntensity {
        +int effort
    }
    class ThresholdIntensity {
        +int percent
        +wattsFor(power) int
    }
    class ExactIntensity {
        +EnduranceMetric metric
        +double value
    }
    class EnduranceEquipment {
        <<enumeration>>
        treadmill
        stairs
        airBike
        bike
        rower
        skiErg
        other
        +EnduranceMetric metric
    }
    class EnduranceMetric {
        <<enumeration>>
        speed
        level
        power
        split
        +format(value) String
        +parse(text) double
    }
    class ProtocolTable {
        +EnduranceEquipment equipment
        +String warmUp
        +String main
        +String coolDown
        +parse(text)$ ProtocolTable
    }
    class WeeklyIntervals {
        +List~ProtocolPart~ first
        +List~WeekChange~ changes
        +parse(text, weeks)$ WeeklyIntervals
    }
    class IntensityTargets {
        +HeartRateZones zones
        +int thresholdPower
        +describe(intensity) String
    }
    class LengthCell {
        +String text
        +LengthUnit unit
        +LengthCell tidied
        +read() SegmentLength
    }
    class SegmentDraft {
        +LengthCell length
        +Intensity intensity
        +bool isRest
        +read() Segment
    }
    class PartDraft {
        <<sealed>>
        +Object id
        +String name
        +read()* ProtocolPart
        +copy()* PartDraft
    }
    class IntervalDraft {
        +IntervalLayout layout
        +List~LengthCell~ lengths
        +SegmentDraft rest
        +SegmentDraft roundRest
    }
    class SequenceDraft {
        +SequenceLayout layout
        +List~SegmentDraft~ stages
        +SegmentDraft rest
        +SegmentDraft roundRest
    }
    class RestDraft {
        +SegmentDraft segment
    }
    class WeeklyDraft {
        +inWeek(week) List~PartDraft~
        +withWeek(week, parts) WeeklyDraft
        +withoutWeek(week) WeeklyDraft
        +sourceOf(week) int
        +readChanges() List~WeekChange~
    }
    class ProtocolDraft {
        +List~SegmentDraft~ warmUp
        +WeeklyDraft main
        +List~SegmentDraft~ coolDown
        +read(week) EnduranceProtocol
    }
    class ProtocolRun {
        +List~ProtocolStep~ steps
        -List~Lap~ laps
        +ProtocolStep current
        +advance(now) bool
        +pause(now)
        +resume(now)
        +skip(now)
        +back(now)
        +finish(now)
        +remainingAt(now) Duration
    }
    class ProtocolController {
        -ProtocolRun run
        -Timer timer
    }
    class EnduranceResult {
        +DateTime startedAt
        +List~Lap~ laps
        +EnduranceMetric metric
        +double output
        +double incline
        +int effort
    }
    class EnduranceHistory {
        +List~EnduranceEntry~ entries
        +List~EnduranceSeries~ series
        +previousFor(exercise) EnduranceEntry
        +comparableTo(entry) List~EnduranceEntry~
        +bestComparisonFor(entry) EnduranceEntry
        +weeksUntil(now, count) List~EnduranceWeek~
    }
    class EnduranceEntry {
        +DateTime date
        +HeartRateTrack heartRate
        +Duration hardTime
        +Duration easyTime
        +double meters
        +double effortLoad
        +climb(fallback) Climb
    }
    class HeartRateZones {
        +int max
        +List~int~ starts
        +int threshold
        +int nearMax
        +zoneOf(beats) int
        +rangeOf(zone) String
        +describe(intensity) String
    }
    class HeartRateTrack {
        +DateTime start
        +List~int~ beats
        +DateTime addedAt
        +fromSamples(samples, addedAt)$ HeartRateTrack
        +between(from, to) Iterable~int~
        +cut(from, to) HeartRateTrack
        +joined(other) HeartRateTrack
    }
    class WatchWorkout {
        +Recording recording
        +String name
        +List~EnduranceExercise~ protocols
        +of(recording, plan, workout, settings, comeback)$ WatchWorkout
        +isPossibleFor(workout)$ bool
        +find(exercise) WatchRun
        +completed(exercise, result, addedAt, history) CompletedWorkout
    }
    class WatchRun {
        +EnduranceExercise exercise
        +bool isClear
        +Duration firstWorkAt
        +ProtocolRun run
        +shiftedBy(change) WatchRun
    }
    class HeartRateAnalysis {
        +double average
        +int highest
        +List~IntervalHeartRate~ intervals
        +HeartRateDrift drift
        +List~Duration~ timeInZones
        +double trimp
        +BeatOutput perBeat
        +of(entry, zones, machine)$ HeartRateAnalysis
        +rangeBetween(from, to) HeartRateRange
    }
    class IntervalHeartRate {
        +int number
        +double average
        +int highest
        +double atEnd
        +int drop
        +int longDrop
        +int lowestAfter
        +Duration timeNearMax
        +Duration nearMaxAfter
    }
    class HeartRateDrift {
        +double from
        +double to
        +double beats
        +double percent
    }
    class BeatOutput {
        +double value
        +String label
    }
    class Recording {
        +Activity activity
        +DateTime start
        +Recording uncorrected
        +fromSamples(samples)$ Recording
        +valuesOf(channel) List~double~
        +average(channel, range) double
        +rangeOf(channel, range) ChannelRange
        +metersIn(range) double
        +cut(range) Recording
        +delayedBy(delay) Recording
    }
    class Activity {
        <<enumeration>>
        +SpeedUnit speedUnit
        +bool hasSteps
        +bool hasTerrain
        +isLike(other) bool
    }
    class Channel {
        <<enumeration>>
        +labelIn(activity) String
        +format(value, activity) String
    }
    class RecordingSetup {
        -Recording source
        +SplitMethod method
        +Recording recording
        +WorkoutSplit split
        +trimmedTo(range) RecordingSetup
        +withSpikes(isKept) RecordingSetup
        +withWrist(isUsed) RecordingSetup
        +placing(protocol, followsChart) RecordingSetup
        +withInterval(range) RecordingSetup
        +appliedTo(other) RecordingSetup
        +isSplitLike(other) bool
    }
    class PlacedProtocol {
        +EnduranceProtocol protocol
        +List~PlacedStep~ steps
        +double clarity
        +bool isClear
        +rangesOf(role) List~TimeRange~
    }
    class WorkoutScheme {
        +String name
        +EnduranceProtocol protocol
        +List~WorkoutScheme~ common$
        +fromPlans(plans)$ List~WorkoutScheme~
    }
    class EffortSignal {
        +List~double~ values
        +bool hasOutput
        +combined(recording)$ List~EffortSignal~
    }
    class WorkoutSplit {
        +List~TimeRange~ work
        +TimeRange warmUp
        +TimeRange coolDown
        +bool hasIntervals
        +restAfter(index) TimeRange
        +partsIn(recording) List~WorkoutPart~
        +entryFrom(recording) EnduranceEntry
    }
    class RecordingAnalysis {
        +HeartRateAnalysis heartRate
        +double effortBeats
        +TimeRange warmUpEnd
        +beatsAt(output) double
        +beatsIn(role) double
        +climbedIn(range) double
        +withZones(zones) RecordingAnalysis
    }
    class HeartRateDoubt {
        <<sealed>>
        +of(recording, zones)$ List~HeartRateDoubt~
    }
    class SensorsDisagree {
        +double difference
        +double share
    }
    class StepRhythm {
        +TimeRange range
        +int beats
    }
    class LevelJump {
        +Duration moment
        +int from
        +int to
        +int count
    }
    class BeatsMissing {
        +double share
    }
    class AboveMaximum {
        +int reached
        +int maximum
    }
    class HeartCost {
        +Duration risesFrom
        +double last
        +double highest
        +of(recording, efficiency, effort)$ HeartCost
    }
    class AerobicCapacity {
        +double estimate
        +double low
        +double high
        +of(recording, split, zones, stepMeters)$ AerobicCapacity
    }
    class Terrain {
        +List~Slope~ climbs
        +Duration moving
        +timeIn(kind) Duration
        +beatsIn(kind) double
        +metersIn(kind) double
        +of(recording, elevation)$ Terrain
    }
    class Slope {
        +TimeRange range
        +double grade
        +double climbPerHour
        +double perHundredBeats
    }
    class WorkoutSeries {
        +List~RecordingAnalysis~ workouts
        +List~OmittedWorkout~ omitted
        +List~SeriesMetric~ metrics
        +like(base, others, analyze, pause)$ WorkoutSeries
        +List~HeartRateOverlay~ overlays
        +valueOf(metric, workout) double
        +trendOf(metric) SeriesTrend
    }
    class HeartRateOverlay {
        <<sealed>>
        +List~RecordingAnalysis~ workouts
        +List~List~ beats
        +WorkoutSplit split
        +String name*
        +of(workouts)$ List~HeartRateOverlay~
        +beatsAt(index, moment) double
    }
    class WholeWorkouts
    class AverageIntervals {
        +fits(workout)$ bool
    }
    class AlignedRecordings {
        +List~Recording~ recordings
        +WorkoutSplit split
        +TimeRange whole
    }
    class SeriesMetric {
        <<enumeration>>
        +noiseOf(value, count) double
    }
    class SeriesTrend {
        +double from
        +double to
        +double usual
        +double margin
        +bool isClear
        +levelAt(workout) double
    }
    class Trend {
        +double slope
        +double change
        +through(points)$ Trend
        +at(x) double
        +usual(noise) double
        +margin(noise) double
    }
    class Efficiency {
        +Channel channel
        +BeatOutput perBeat
        +EfficiencyChange change
        +List~EffortPoint~ points
        +of(recording, split)$ Efficiency
    }
    class Elevation {
        +double steepestUp
        +double steepestDown
        +inRange(range) UpAndDown
        +flatSpeedIn(range) double
        +profile(step) List~double~
        +of(recording)$ Elevation
    }
    class BestEfforts {
        +List~FastestDistance~ distances
        +highest(channel, time) BestAverage
    }
    class PowerSummary {
        +double average
        +double normalized
        +double variability
    }
    class MovementTechnique {
        +List~TechniqueTrait~ traits
    }
    class HeartRateSpikes {
        +int count
        +Recording removed
        +of(recording)$ HeartRateSpikes
    }
    class RecordingComparison {
        +RecordingAnalysis before
        +RecordingAnalysis after
        +List~Channel~ channels
        +int commonIntervals
        +aligned(byIntervals) AlignedRecordings
    }
    class Report {
        <<abstract>>
        +Set~ReportSection~ sections
        +String comment
        +String title*
        +List~String~ paragraphs*
        +List~Widget~ parts*
        +String message
    }
    class RecordingReport {
        +RecordingAnalysis analysis
        +sectionsOf(analysis)$ List~RecordingSection~
    }
    class SeriesReport {
        +SeriesMetric metric
        +SeriesConclusion conclusion
        +String caution
        +sectionsOf(series, metric)$ List~SeriesSection~
    }
    class StairMachine {
        <<enumeration>>
        +double stepMeters
        +stepsPerMinuteAt(level) double
        +climb(stepsPerMinute, minutes) double
    }
    class RampUp {
        +List~RampSet~ sets
        +double barKg
        +parse(text)$ RampUp
        +weightsFor(targetKg) List~double~
    }
    class RampSet {
        +int reps
        +RampLoad load
    }
    class RampLoad {
        <<sealed>>
        +String label
        +weightFor(targetKg, barKg)* double
    }
    class RampSetDraft {
        +String reps
        +String weight
        +RampUnit unit
        +read() RampSet
        +readAll(sets, barKg)$ RampUp
    }
    class ExerciseLibrary {
        -Map byName
        +search(query) List~Exercise~
    }
    class ExerciseList {
        +List~Exercise~ exercises
        +List~String~ skippedLines
        +parse(text)$ ExerciseList
        +endBlockBefore(index) String
    }
    class WorkoutSession {
        +bool assistantEnabled
        +WorkoutVariant variant
        +Map attemptTargets
        +WorkoutOrigin origin
        -List results
        -Map targetWeights
        -bool isFinished
        +double bodyWeightKg
        +setBodyWeight(kilograms)
        +logSet(stepIndex, result)
        +undoLastSet(stepIndex) SetResult
        +startRun(stepIndex, now) ProtocolRun
        +runFor(stepIndex) ProtocolRun
        +setTargetWeight(stepIndex, kilograms)
        +nextStepAfter(stepIndex) int
        +stepAfterSet(stepIndex) int
        +setsDoneIn(stepIndex) int
        +pendingSide(stepIndex) Side
        +startSideFor(stepIndex) Side
        +finish(finishedAt) CompletedWorkout
    }
    class CompletedWorkout {
        +String workoutName
        +List~ExerciseLog~ logs
        +double bodyWeightKg
        +WorkoutOrigin origin
        +String comment
        +HeartRateTrack heartRate
        +Duration duration
        +withComment(comment) CompletedWorkout
        +withHeartRate(track) CompletedWorkout
        +heartRateFrom(track) HeartRateTrack
        +withoutBodyWeight() CompletedWorkout
    }
    class WorkoutOrigin {
        +String planId
        +String planName
        +String workoutName
        +String trainer
        +int week
        +bool isFromTrainer
    }
    class Weekday {
        <<enumeration>>
        monday
        sunday
        +String label
        +named(text)$ Weekday
    }
    class TrainingWeek {
        +DateTime monday
        +DateTime sunday
        +TrainingWeek previous
        +TrainingWeek next
        +dateOf(day) DateTime
        +contains(date) bool
    }
    class SkipReason {
        +SkipCause cause
        +String note
        +String label
    }
    class SkipCause {
        <<enumeration>>
        illness
        noTime
        fatigue
        other
    }
    class SkippedWorkout {
        +TrainingWeek week
        +String planId
        +String workoutName
        +SkipReason reason
        +withReason(reason) SkippedWorkout
    }
    class WeekResults {
        +TrainingWeek week
        +List~CompletedWorkout~ done
        +List~SkippedWorkout~ skipped
        +bool isOver
        +int planned
        +split(done, skipped)$ List~WeekResults~
    }
    class TrainerResults {
        +String trainer
        -List~TrainingPlan~ plans
        -List~CompletedWorkout~ workouts
        +of(plans, history, sharing)$ List~TrainerResults~
        +readyAt(now) List~WeekResults~
        +unsentAt(now) List~WeekResults~
        +weeksAt(now) List~WeekResults~
        +markOf(week, at) SentMark
    }
    class ResultSharing {
        +String senderId
        +bool includesBodyWeight
        +bool includesHeartRate
        +bool reminds
        +Map~String, SentMark~ sent
        +List~SkippedWorkout~ reasons
        +wasSent(workout) bool
        +withReason(workouts, reason) ResultSharing
        +withSent(planIds, mark) ResultSharing
    }
    class SentMark {
        +TrainingWeek week
        +DateTime at
        +bool isWhole
        +DateTime heartRatesAt
        +closes(week) bool
        +includes(workout) bool
        +includesHeartRateOf(workout) bool
    }
    class ClientReport {
        +String senderId
        +String name
        +DateTime sentAt
        +List~CompletedWorkout~ workouts
        +List~SkippedWorkout~ skipped
        +HeartRateZones heartRateZones
        +of(weeks, sharing, name, sentAt, zones)$ ClientReport
    }
    class Client {
        +String id
        +String name
        +Set~String~ senderIds
        +DateTime lastReportAt
        +HeartRateZones heartRateZones
        +List~WeekResults~ weeks
        +from(report, id)$ Client
        +receive(report) Client
        +completedWith(other) Client
    }
    class ReportImport {
        +ClientReport report
        +Client known
        +List~Client~ namesakes
        +bool isKnown
        +of(report, clients, newId)$ ReportImport
        +resultFor(client) Client
    }
    class ExerciseLog {
        +String exerciseName
        +List~SetResult~ results
        +Exercise exercise
        +double relief
        +bool isRelieved
        +int setCount
        +setNumber(index) int
    }
    class SetResult {
        +Measure measure
        +int value
        +double weightKg
        +int reserve
        +Side side
        +bool toFailure
        +String summary
    }
    class SplitSetResult {
        +List~SetPart~ parts
    }
    class TrainingHistory {
        -List~CompletedWorkout~ workouts
        +previousFor(exercise, isTest, reshape) PreviousPerformance
        +comebackAt(today) Comeback
        +List~ExerciseSummary~ exercises
        +bodyWeights List
        +double latestBodyWeightKg
        +exerciseNamed(name) ExerciseSummary
        +before(moment) TrainingHistory
    }
    class PreviousPerformance {
        +DateTime date
        +bool isComparable
        +double weightIncreaseKg
        +WeightAdvice advice
        +resultFor(setIndex, side) SetResult
        +suggestedWeight(setIndex, side) double
        +withAdvice(advice) PreviousPerformance
    }
    class WeightAdvice {
        +AdviceKind kind
        +double changeKg
        +double loadKg
        +String note
        +Relief relief
        +double reduction
        +repTarget(previousReps) int
        +weightAfter(previousKg) double
    }
    class ProgressionAdvisor {
        +OneRepMaxModel model
        +adviseFor(exercise, comparable, samples, today, comeback, variant) WeightAdvice
        +previousFor(history, exercise, today, variant) PreviousPerformance
    }
    class TrainingBreak {
        +int days
        +int weeks
        +double reduction
        +between(last, today)$ TrainingBreak
    }
    class Comeback {
        +DateTime since
        +double startReduction
        +int weeks
        +latest(workouts, today)$ Comeback
        +weekAt(date) int
        +reductionAt(date) double
        +hasFewerSetsAt(date) bool
        +trim(workout)$ Workout
    }
    class Relief {
        +double reduction
        +double fullWeightKg
        +wasTaken(results) bool
    }
    class TodaysWorkout {
        +Workout workout
        +WorkoutVariant variant
        +TaperPhase taperPhase
        +Comeback comeback
        +of(plan, workout, now, settings, comeback)$ TodaysWorkout
    }
    class LighterWeek {
        <<utility>>
        +apply(workout)$ Workout
        +lighten(exercise)$ Exercise
        +setsFor(sets)$ int
    }
    class SetCorrector {
        +bool onlyDown
        +after(exercise, today, nextSetIndex, curve, bodyWeightKg) SetCorrection
    }
    class SetCorrection {
        +double weightKg
        +int reps
        +String reason
        +String label
    }
    class SignalFinder {
        +double reserveCorrection
        +SignalReader reader
        +after(workout, history) List~AssistantSignal~
        +afterAll(workouts, history) List~AssistantSignal~
    }
    class SignalReader {
        <<enumeration>>
        athlete
        client
        trainer
    }
    class AssistantSignal {
        +SignalKind kind
        +String message
        +bool suggestsLighterWeek
        +double suggestedCorrection
    }
    class ProgressionMode {
        <<enumeration>>
        auto
        doubleProgression
        loadToReserve
    }
    class StrengthState {
        +double oneRepMaxKg
        +double k
        +loadFor(reps, reserve) double
        +reportedRepsAt(loadKg) double
        +repsToFailureAt(loadKg) double
        +fromSet(loadKg, reps, reserve, curve)$ StrengthState
    }
    class ExerciseSummary {
        +String name
        +List~ExerciseEntry~ entries
        +bool hasWeights
    }
    class ExerciseEntry {
        +DateTime date
        +String workoutName
        +double heaviestKg
        +double estimatedOneRepMaxKg
        +double bodyWeightKg
        +loadOf(result) double
    }
    class StrengthSample {
        +DateTime date
        +double loadKg
        +int reps
        +int reportedReserve
        +int plannedReserve
        +bool toFailure
        +ReserveSource source
        +of(entry)$ StrengthSample
        +fromSummary(summary)$ List~StrengthSample~
    }
    class OneRepMaxModel {
        <<interface>>
        +estimates(samples) List~OneRepMaxEstimate~
        +stateAt(samples, date) StrengthState
    }
    class ClassicModel
    class ExperimentalModel {
        +double reserveCorrection
        +curveOf(samples) StrengthCurve
        +analyze(samples) StrengthAnalysis
    }
    class StrengthAnalysis {
        +List~OneRepMaxEstimate~ estimates
        +StrengthCurve curve
        +EstimateQuality quality
    }
    class StrengthCurve {
        +double k
        +double kSd
        +int pairs
        +bool isPersonal
    }
    class OneRepMaxEstimate {
        +DateTime date
        +double kilograms
        +double lowKg
        +double highKg
    }
    class ModelComparison {
        +int count
        +double classicErrorReps
        +double experimentalErrorReps
        +of(samples, experimental)$ ModelComparison
        +combine(parts)$ ModelComparison
    }
    class Side {
        <<enumeration>>
        left
        right
        +Side other
    }
    class Countdown {
        -Duration elapsedBefore
        -DateTime startedAt
        +Duration preparation
        +Duration preparationLeft
        +bool isPreparing
        +Duration remaining
        +start()
        +skipPreparation()
        +pause()
        +reset()
        +extend(by)
    }
    class CountdownController {
        -Countdown countdown
        -Timer timer
    }
    class Signal {
        <<enumeration>>
        tick
        start
        end
    }
    class PercentRow {
        +int percent
        +int formulaReps
        +IntRange observed
    }
    class EffortUnit {
        <<enumeration>>
        +convert(text) String
        +hasHalves(text) bool
    }
    class PlateCalculator {
        +double barKg
        +List~double~ plates
        +solve(totalKg) PlateSolution
    }
    class LoadedBar {
        +double barKg
        +List~double~ platesPerSide
        +double totalKg
    }
    class Language {
        <<enumeration>>
        polish
        english
        +String code
        +forSystem(code)$ Language
    }
    class PlanRepository {
        <<interface>>
        +loadAll() List~TrainingPlan~
    }
    class EditablePlanRepository {
        <<interface>>
        +save(plan)
        +delete(plan)
    }
    class JsonStore {
        <<interface>>
        +readAll(decode, onDamaged) List
        +write(name, json)
        +delete(name)
    }
    class DamageReport {
        <<interface>>
        +loadDamaged() List~DamagedEntry~
        +deleteDamaged(entry)
    }
    class DamagedEntry {
        +String name
        +StorageException error
    }
    class JsonFileStore {
        -Future last
    }
    class IndexedDbStore {
        -String storeName
    }
    class LocalStorageStore {
        +String prefix
    }
    class SpareStore {
        -JsonStore main
        -JsonStore spare
    }
    class BrowserDatabase {
        +String name
        +List~String~ storeNames
        +open() IDBDatabase
        +forget(lost)
    }
    class AppStores {
        +JsonStore plans
        +JsonStore history
        +JsonStore unfinished
        +JsonStore settings
        +JsonStore clients
    }
    class HistoryRepository {
        <<interface>>
        +Stream changes
        +loadAll() List~CompletedWorkout~
        +add(workout)
        +remove(workout)
        +loadUnfinished() SavedSession
        +saveUnfinished(saved)
        +discardUnfinished()
    }
    class ClientRepository {
        <<interface>>
        +Stream changes
        +loadAll() List~Client~
        +save(client)
        +delete(client)
    }
    class ShareCode~T~ {
        <<abstract>>
        +String marker*
        +int version*
        +String missingMessage*
        +String incompleteMessage*
        +isIn(text) bool
        +encode(content) String
        +decode(text) T
        +toJson(content)* Map
        +fromFields(fields)* T
    }
    class BackupService {
        +create() Backup
        +countDamaged() int
        +additionsFrom(backup, newId) BackupAdditions
        +add(additions)
    }
    class Backup {
        +List~TrainingPlan~ plans
        +List~CompletedWorkout~ history
        +List~Client~ clients
        +ResultSharing sharing
    }
    class AppSettings {
        +AppStyle style
        +AccentColor actions
        +AccentColor timer
        +bool keepScreenOn
        +String authorName
        +EstimateMethod estimateMethod
        +double reserveCorrection
        +bool suggestsWeights
        +bool correctsSets
        +bool showsSignals
        +DateTime lighterWeekFrom
        +Map~String, Duration~ preparations
        +Set~double~ missingPlates
        +Language language
        +bool showsClients
        +ResultSharing resultSharing
        +HeartRateZones heartRateZones
        +int thresholdPower
        +IntensityTargets intensityTargets
        +StairMachine stairMachine
        +isLighterWeek(now) bool
        +languageFor(systemCode) Language
        +preparationFor(exerciseName) Duration
        +OneRepMaxModel oneRepMaxModel
        +styleFor(systemIsDark) AppStyle
        +withStyle(style) AppSettings
        +withDefaultAppearance() AppSettings
    }
    class SettingsController {
        -AppSettings current
        +load(repository)$ SettingsController
        +change(settings)
    }
    class SettingsRepository {
        <<interface>>
        +load() AppSettings
        +save(settings)
    }
    class AppException {
        <<sealed>>
        +String message
    }

    TrainingPlan *-- "1..*" PlanBlock
    TrainingPlan *-- "0..1" PlanSchedule
    TrainingPlan ..> PlanWeek : wyznacza
    PlanBlock *-- "0..*" Workout
    PlanWeek --> PlanBlock
    PlanSchedule --> TrainingWeek
    IdleWeeks ..> TrainingPlan : przesuwa
    Exercise *-- "0..*" WeekChange
    TrainingPlan --> "0..1" PlanSource : od trenera
    PlanImport --> TrainingPlan : nowa i poprzednia wersja
    Workout *-- "0..*" WorkoutStep
    WorkoutStep *-- Exercise
    Exercise <|-- StrengthExercise
    Exercise <|-- RepTotalExercise
    Exercise <|-- TimedExercise
    Exercise <|-- DistanceExercise
    Exercise <|-- EnduranceExercise
    Exercise <|-- SpecialExercise
    Exercise --> "0..1" SideSets : różna liczba serii
    StrengthExercise *-- "0..1" SetPattern
    SetPattern <|-- BackOff
    SetPattern <|-- Pyramid
    SetPattern ..> PatternSet : układa serie
    Pyramid *-- "1..*" PatternSet
    PyramidDraft ..> Pyramid : tworzy
    SpecialExercise *-- Technique
    Technique <|-- PausedTechnique
    Technique <|-- ClockedTechnique
    Technique <|-- DropSet
    Technique <|-- TimedAmrap
    PausedTechnique <|-- Cluster
    PausedTechnique <|-- RestPause
    ClockedTechnique <|-- TimedReps
    ClockedTechnique <|-- Emom
    ClockedTechnique ..> EnduranceProtocol : rozkłada serię na
    WeekChange --> "0..1" Technique
    WeekChange --> "0..1" SetPattern
    EnduranceExercise *-- EnduranceProtocol
    EnduranceExercise --> EnduranceEquipment
    EnduranceEquipment --> "0..1" EnduranceMetric
    EnduranceProtocol *-- "1..*" ProtocolPart
    EnduranceProtocol ..> ProtocolStep : rozkłada na
    ProtocolPart <|-- RepeatedPart
    ProtocolPart <|-- RestPart
    RepeatedPart <|-- IntervalPart
    RepeatedPart <|-- SequencePart
    IntervalPart *-- "1..*" SegmentLength
    IntervalPart --> "0..1" Intensity
    SequencePart *-- "2..*" Stage
    Stage *-- SegmentLength
    Stage --> "0..1" Intensity
    ProtocolTemplate *-- "1..*" ProtocolPart
    ProtocolStep --> "0..1" Intensity
    Intensity <|-- ZoneIntensity
    Intensity <|-- TargetIntensity
    Intensity <|-- AllOutIntensity
    Intensity <|-- HeartRateIntensity
    Intensity <|-- PerceivedIntensity
    Intensity <|-- ThresholdIntensity
    Intensity <|-- ExactIntensity
    IntensityTargets --> "0..1" HeartRateZones
    IntensityTargets ..> Intensity : opisuje
    AppSettings ..> IntensityTargets : tworzy
    ProtocolDraft *-- "0..*" SegmentDraft
    ProtocolDraft *-- WeeklyDraft
    ProtocolDraft ..> EnduranceProtocol : czyta z komórek
    WeeklyDraft *-- "0..*" PartDraft : na każdy tydzień
    WeeklyDraft ..> WeekChange : tworzy
    PartDraft <|-- IntervalDraft
    PartDraft <|-- SequenceDraft
    PartDraft <|-- RestDraft
    PartDraft ..> ProtocolPart : czyta z komórek
    IntervalDraft *-- "1..*" LengthCell
    SequenceDraft *-- "2..*" SegmentDraft
    RestDraft *-- SegmentDraft
    SegmentDraft *-- LengthCell
    WeekChange --> "0..*" ProtocolPart
    WeeklyIntervals ..> WeekChange : tworzy
    ProtocolTable ..> EnduranceEquipment
    ProtocolRun o-- "1..*" ProtocolStep
    ProtocolController *-- ProtocolRun
    WorkoutSession *-- "0..*" ProtocolRun
    SetResult <|-- EnduranceResult
    SetResult <|-- SplitSetResult
    EnduranceResult --> "0..1" StairMachine
    EnduranceHistory *-- "0..*" EnduranceEntry
    EnduranceEntry --> EnduranceExercise
    EnduranceEntry --> EnduranceResult
    HeartRateZones ..> Intensity : opisuje
    AppSettings --> "0..1" HeartRateZones
    CompletedWorkout --> "0..1" HeartRateTrack
    EnduranceEntry --> "0..1" HeartRateTrack
    HeartRateAnalysis --> EnduranceEntry
    HeartRateAnalysis --> HeartRateTrack
    HeartRateAnalysis --> "0..1" HeartRateZones
    HeartRateAnalysis *-- "0..*" IntervalHeartRate
    HeartRateAnalysis *-- "0..1" HeartRateDrift
    HeartRateAnalysis *-- "0..1" BeatOutput
    Recording --> Activity
    Recording o-- "1..*" Channel : pomiary co sekundę
    Recording --> "0..1" HeartRateZones
    RecordingSetup --> Recording : poprawia kopię
    RecordingSetup --> WorkoutSplit
    RecordingSetup --> "0..1" HeartRateSpikes
    RecordingSetup --> "0..1" EnduranceProtocol
    RecordingSetup *-- "0..1" PlacedProtocol
    PlacedProtocol --> EnduranceProtocol
    PlacedProtocol ..> EffortSignal : szuka miejsca
    WorkoutScheme --> EnduranceProtocol
    AppSettings o-- "0..*" WorkoutScheme : własne schematy
    EffortSignal ..> Recording
    WorkoutSplit ..> EffortSignal : odcinki z sygnału
    WorkoutSplit ..> EnduranceEntry : tworzy
    RecordingAnalysis --> Recording
    RecordingAnalysis --> WorkoutSplit
    RecordingAnalysis *-- "0..1" HeartRateAnalysis
    RecordingAnalysis *-- "0..1" Efficiency
    RecordingAnalysis *-- "0..1" Elevation
    RecordingAnalysis *-- BestEfforts
    RecordingAnalysis *-- "0..1" PowerSummary
    RecordingAnalysis *-- "0..1" MovementTechnique
    RecordingAnalysis *-- "0..1" Terrain
    RecordingAnalysis *-- "0..1" AerobicCapacity
    RecordingAnalysis *-- "0..*" HeartRateDoubt
    HeartRateDoubt <|-- SensorsDisagree
    HeartRateDoubt <|-- StepRhythm
    HeartRateDoubt <|-- LevelJump
    HeartRateDoubt <|-- BeatsMissing
    HeartRateDoubt <|-- AboveMaximum
    Terrain --> Elevation
    Terrain *-- "0..*" Slope : podejścia
    Efficiency --> "0..1" Elevation : tempo po płaskim
    Efficiency *-- BeatOutput
    Efficiency *-- "0..1" HeartCost : długi wysiłek
    RecordingComparison o-- "2" RecordingAnalysis
    RecordingComparison ..> AlignedRecordings : tworzy
    WorkoutSeries o-- "1..*" RecordingAnalysis
    WorkoutSeries ..> RecordingSetup : dzieli tak samo
    WorkoutSeries ..> SeriesMetric
    WorkoutSeries ..> SeriesTrend : tworzy
    WorkoutSeries ..> HeartRateOverlay : tętno na jednej osi
    HeartRateOverlay <|-- WholeWorkouts
    HeartRateOverlay <|-- AverageIntervals
    HeartRateOverlay o-- "2..*" RecordingAnalysis
    WholeWorkouts ..> AlignedRecordings
    SeriesTrend *-- Trend
    HeartRateAnalysis ..> Trend : równość wysiłku
    Report <|-- RecordingReport
    Report <|-- SeriesReport
    RecordingReport --> RecordingAnalysis
    SeriesReport --> WorkoutSeries
    WatchWorkout --> Recording
    WatchWorkout ..> TodaysWorkout : plan z dnia treningu
    WatchWorkout ..> WatchRun : szuka protokołu
    WatchWorkout ..> CompletedWorkout : tworzy
    WatchRun --> EnduranceExercise
    WatchRun ..> ProtocolRun : tworzy
    Client --> "0..1" HeartRateZones
    AppSettings --> "0..1" StairMachine
    StrengthExercise *-- IntRange
    StrengthExercise *-- Tempo
    StrengthExercise *-- "0..1" RampUp
    RampUp *-- "1..*" RampSet
    RampSet *-- RampLoad
    RampLoad <|-- BarLoad
    RampLoad <|-- BodyweightLoad
    RampLoad <|-- PercentLoad
    RampLoad <|-- KilogramLoad
    RampSetDraft ..> RampSet : czyta z komórek
    ExerciseLibrary o-- Exercise
    ExerciseList *-- Exercise
    ExerciseBlocks ..> Exercise
    Workout ..> ExerciseBlocks
    DistanceExercise *-- IntRange
    WorkoutSession --> Workout
    WorkoutSession *-- "0..*" SetResult
    WorkoutSession ..> CompletedWorkout : tworzy
    CompletedWorkout *-- "1..*" ExerciseLog
    ExerciseLog *-- "1..*" SetResult
    SetResult --> "0..1" Side
    ExerciseLog --> "0..1" Exercise : rozpis z dnia treningu
    Workout --> "0..1" Weekday : dzień
    TrainingPlan ..> WorkoutOrigin : tworzy
    WorkoutSession --> "0..1" WorkoutOrigin
    CompletedWorkout --> "0..1" WorkoutOrigin : z którego planu
    TrainingWeek ..> Weekday
    TrainerResults o-- "0..*" TrainingPlan
    TrainerResults o-- "0..*" CompletedWorkout
    TrainerResults --> ResultSharing
    TrainerResults ..> WeekResults : tworzy
    WeekResults --> TrainingWeek
    WeekResults o-- "0..*" CompletedWorkout
    WeekResults *-- "0..*" SkippedWorkout
    SkippedWorkout --> TrainingWeek
    SkippedWorkout --> "0..1" SkipReason
    SkipReason --> SkipCause
    ResultSharing *-- "0..*" SentMark
    ResultSharing *-- "0..*" SkippedWorkout
    SentMark --> TrainingWeek
    ClientReport ..> WeekResults : powstaje z
    ClientReport ..> ResultSharing
    Client o-- "0..*" CompletedWorkout
    Client ..> ClientReport : przyjmuje
    Client ..> WeekResults : tworzy
    ReportImport --> ClientReport
    ReportImport --> "0..*" Client
    TrainingHistory o-- "0..*" CompletedWorkout
    TrainingHistory ..> PreviousPerformance : tworzy
    TrainingHistory ..> ExerciseSummary : tworzy
    ExerciseSummary *-- "1..*" ExerciseEntry
    ExerciseEntry --> ExerciseLog
    PreviousPerformance --> ExerciseLog
    StrengthSample ..> ExerciseEntry : powstaje z
    OneRepMaxModel <|.. ClassicModel
    OneRepMaxModel <|.. ExperimentalModel
    OneRepMaxModel ..> StrengthSample
    OneRepMaxModel ..> OneRepMaxEstimate : tworzy
    ExperimentalModel ..> StrengthAnalysis : tworzy
    StrengthAnalysis *-- StrengthCurve
    StrengthAnalysis *-- "1..*" OneRepMaxEstimate
    ModelComparison ..> OneRepMaxModel : porównuje
    OneRepMaxModel ..> StrengthState : tworzy
    ProgressionAdvisor o-- OneRepMaxModel
    ProgressionAdvisor ..> WeightAdvice : tworzy
    ProgressionAdvisor ..> TrainingHistory : czyta
    PreviousPerformance --> "0..1" WeightAdvice
    StrengthExercise --> ProgressionMode
    AppSettings ..> OneRepMaxModel : wybiera
    ProgressionAdvisor ..> Comeback
    TrainingHistory ..> Comeback : wyznacza
    Comeback *-- TrainingBreak
    WeightAdvice --> "0..1" Relief
    WorkoutSession o-- "0..*" Relief
    TodaysWorkout --> "0..1" Comeback
    TodaysWorkout ..> LighterWeek
    TodaysWorkout ..> Taper
    LighterWeek ..> Workout : tworzy lżejszy
    SetCorrector ..> StrengthState
    SetCorrector ..> SetCorrection : tworzy
    SignalFinder ..> TrainingHistory : czyta
    SignalFinder ..> ExperimentalModel
    SignalFinder ..> AssistantSignal : tworzy
    SignalFinder --> SignalReader
    TrainingPlan *-- "0..*" TestDay
    TestDay *-- "1..*" TestedExercise
    TestedExercise --> TestKind
    TestDay ..> TaperPhase : wyznacza
    Taper ..> Workout : tworzy krótszy
    WorkoutSession --> "0..1" WorkoutVariant
    CompletedWorkout --> "0..1" WorkoutVariant
    ExperimentalModel ..> StrengthForecast : prognozuje
    TestPrediction --> StrengthForecast
    TestWorkout ..> TestedExercise
    AttemptCorrector ..> Attempts
    AttemptCorrector ..> SetCorrection : tworzy
    Exercise --> "0..1" Side : startSide
    CountdownController *-- Countdown
    CountdownController ..> Signal : gra
    PlateCalculator ..> LoadedBar : tworzy
    AppSettings --> "0..1" Language
    AppSettings *-- ResultSharing
    PlanRepository <|.. AssetPlanRepository
    PlanRepository <|-- EditablePlanRepository
    EditablePlanRepository <|.. StoredPlanRepository
    HistoryRepository <|.. StoredHistoryRepository
    ClientRepository <|.. StoredClientRepository
    ClientRepository ..> Client
    ShareCode <|-- PlanCode
    ShareCode <|-- ResultsCode
    PlanCode ..> TrainingPlan
    ResultsCode ..> ClientReport
    JsonStore <|.. JsonFileStore
    JsonStore <|.. IndexedDbStore
    JsonStore <|.. LocalStorageStore
    JsonStore <|.. SpareStore
    SpareStore o-- "2" JsonStore : główne i zapasowe
    JsonStore ..> DamagedEntry : zgłasza
    DamageReport <|-- EditablePlanRepository
    DamageReport <|-- HistoryRepository
    DamageReport <|-- ClientRepository
    DamageReport ..> DamagedEntry
    IndexedDbStore o-- BrowserDatabase
    AppStores *-- JsonStore
    StoredPlanRepository o-- JsonStore
    StoredHistoryRepository o-- JsonStore
    StoredClientRepository o-- JsonStore
    SettingsRepository <|.. StoredSettingsRepository
    StoredSettingsRepository o-- JsonStore
    SettingsController o-- SettingsRepository
    SettingsController *-- AppSettings
    BackupService o-- EditablePlanRepository
    BackupService o-- HistoryRepository
    BackupService o-- ClientRepository
    BackupService ..> Backup
    HistoryRepository ..> WorkoutSession
    PlanRepository ..> TrainingPlan
    HistoryRepository ..> CompletedWorkout
    AppException <|-- ValidationException
    ValidationException <|-- CellException
    AppException <|-- SessionStateException
    AppException <|-- StorageException
```

## Mapa koncepcji obiektowych

| Koncepcja | Klasy i pliki | Uzasadnienie |
|---|---|---|
| **Hermetyzacja** | `WorkoutSession` ([workout_session.dart](lib/domain/workout_session.dart)), `Countdown` ([countdown.dart](lib/domain/countdown.dart)), `TestDay` ([strength_test.dart](lib/domain/strength_test.dart)), `TrainerResults` ([trainer_results.dart](lib/domain/trainer_results.dart)), `ProtocolRun` ([protocol_run.dart](lib/domain/protocol_run.dart)), `HeartRateAnalysis` ([heart_rate_analysis.dart](lib/domain/heart_rate_analysis.dart)), `RecordingSetup` ([recording_setup.dart](lib/domain/recording/recording_setup.dart)), `WatchWorkout` ([watch_workout.dart](lib/domain/watch_workout.dart)), `WorkoutSeries` ([workout_series.dart](lib/domain/recording/workout_series.dart)), `WeeklyDraft` ([protocol_draft.dart](lib/domain/protocol_draft.dart)) | Wyniki treningu są prywatne i zmieniają się tylko przez `logSet` i `undoLastSet`. Te metody nie dopuszczą serii ponad plan, wyniku w rozgrzewce ani zmiany po zakończeniu. Sesja sama wie, dokąd prowadzi superseria (`nextStepAfter`, `stepAfterSet`), więc ekran tylko pyta o następny krok. Na zewnątrz wychodzą listy tylko do odczytu. Dzień testu sam wie, w jakiej fazie taperu jest dany dzień (`phaseAt`), więc ekrany nie liczą dni do testu na własną rękę. Tak samo `TrainerResults` ukrywa zasady tygodnia: ekrany pytają tylko, co jest gotowe do wysłania (`readyAt`) i czego trener nie dostał (`unsentAt`). `ProtocolRun` trzyma numer odcinka, pauzy i listę zrobionych odcinków, a z zewnątrz można tylko podać mu godzinę albo nacisnąć „pauza” i „dalej”, więc ekran nie może zgubić ani powtórzyć odcinka. `HeartRateAnalysis` powstaje tylko przez `of`, które zwraca `null`, gdy zegarek nic w tym protokole nie zmierzył, więc każda gotowa analiza ma z czego podać średnią. `RecordingSetup` trzyma oryginalny zapis z pliku prywatnie, a każda poprawka daje nowy obiekt, więc nie da się go zepsuć i zawsze można poprawkę cofnąć. `WatchWorkout` ukrywa, jaki tydzień planu był w dniu treningu, gdzie w pliku jest protokół i do którego wpisu historii dopisać wynik: ekran podaje plik, a dostaje gotowy trening. `WorkoutSeries` sama decyduje, który trening pasuje do reszty, a niepasujące oddaje z powodem, więc ekran nie może przypadkiem policzyć kierunku zmian z nieporównywalnych treningów. `WeeklyDraft` ukrywa, które tygodnie mają własną część główną: kreator pyta o wybrany tydzień (`inWeek`) i oddaje zmieniony (`withWeek`), a szkic sam pilnuje, żeby zmiana przeszła na dalsze tygodnie i żeby wersja taka sama jak w poprzednim tygodniu zniknęła. Plany są niezmienne: kreator tworzy nowy plan po każdej zmianie, więc cofnięcie to powrót do poprzedniego. |
| **Abstrakcja** | `PlanRepository`, `EditablePlanRepository` ([plan_repository.dart](lib/data/plan_repository.dart)), `HistoryRepository` ([history_repository.dart](lib/data/history_repository.dart)), `ClientRepository` ([client_repository.dart](lib/data/client_repository.dart)), `SettingsRepository` ([settings_repository.dart](lib/data/settings_repository.dart)), `JsonStore` ([json_store.dart](lib/data/json_store.dart)), `FileExchange` ([file_exchange.dart](lib/ui/file_exchange.dart)), `Report`, `ReportSection` ([report.dart](lib/ui/recording/report.dart)) | Ekrany nie wiedzą, skąd są dane ani jak system pokazuje okno wyboru pliku. Przykładowe plany są tylko do odczytu, a własne można też zapisywać, więc kompilator nie pozwoli zmienić przykładowych. Repozytoria nie wiedzą, czy zapisują do plików, czy do bazy przeglądarki: znają tylko `JsonStore`. Testy podstawiają dane w pamięci. Ekran raportu zna tylko `Report` i listę jego części, więc raport z całej serii nie wymagał w nim żadnej zmiany poza wydzieleniem tej klasy. |
| **Dziedziczenie** | `Exercise` → `StrengthExercise`, `TimedExercise`, `DistanceExercise` ([exercise.dart](lib/domain/exercise.dart)), `EnduranceExercise` ([endurance_exercise.dart](lib/domain/endurance_exercise.dart)), `SpecialExercise` ([special_exercise.dart](lib/domain/special_exercise.dart)), `RepTotalExercise` ([rep_total_exercise.dart](lib/domain/rep_total_exercise.dart)); `SetPattern` → `BackOff`, `Pyramid` ([set_pattern.dart](lib/domain/set_pattern/set_pattern.dart)); `Technique` → `PausedTechnique` (`Cluster`, `RestPause`), `ClockedTechnique` (`TimedReps`, `Emom`), `DropSet`, `TimedAmrap` ([technique.dart](lib/domain/technique/technique.dart)); `SetResult` → `EnduranceResult` ([endurance_result.dart](lib/domain/endurance_result.dart)), `SplitSetResult` ([split_set_result.dart](lib/domain/split_set_result.dart)); `Intensity` → `ZoneIntensity`, `TargetIntensity`, `AllOutIntensity`, `HeartRateIntensity`, `PerceivedIntensity`, `ThresholdIntensity`, `ExactIntensity` ([intensity.dart](lib/domain/intensity.dart)); `ProtocolPart` → `RepeatedPart` (`IntervalPart`, `SequencePart`), `RestPart` ([protocol_part.dart](lib/domain/protocol_part.dart)); `PartDraft` → `IntervalDraft`, `SequenceDraft`, `RestDraft` ([protocol_draft.dart](lib/domain/protocol_draft.dart)); `RampLoad` → `BarLoad`, `BodyweightLoad`, `PercentLoad`, `KilogramLoad` ([ramp_up.dart](lib/domain/ramp_up.dart)); `ShareCode<T>` → `PlanCode`, `ResultsCode` ([share_code.dart](lib/data/share_code.dart)); `ValueAxis` → `HeartRateAxis`, `PlainAxis`, `SpeedAxis`, `PercentAxis` ([chart_axis.dart](lib/ui/widgets/chart_axis.dart)); `HeartRateDoubt` → `SensorsDisagree`, `StepRhythm`, `BeatsMissing`, `AboveMaximum` ([heart_rate_doubts.dart](lib/domain/recording/heart_rate_doubts.dart)); `HeartRateOverlay` → `WholeWorkouts`, `AverageIntervals` ([heart_rate_overlay.dart](lib/domain/recording/heart_rate_overlay.dart)); `Report` → `RecordingReport`, `SeriesReport` ([series_report.dart](lib/ui/recording/series_report.dart)) | Serie, przerwa, RIR i ich walidacja są wspólne. Klasy pochodne dodają tylko to, co je różni: powtórzenia i tempo, czas, długości toru albo cały protokół. Dzięki temu trening wytrzymałościowy korzysta z tego samego planu, historii i kodów co siłowy. Techniki specjalistyczne mają dwa poziomy: klasy pośrednie mówią, kto odmierza czas (ćwiczący kończy część i rusza krótka przerwa albo zegar prowadzi całą serię), więc ekran treningu ma jeden widok na rodzaj, a nie na technikę. Wynik serii w częściach dodaje do zwykłego wyniku tylko listę części, dlatego historia i „Poprzednio” czytają go jak każdy inny. Intensywność odcinka ma siedem rodzajów, a każdy sam wie, której strefie mniej więcej odpowiada (`level`) i jak się go zapisuje (`notation`). Element części głównej ma klasę pośrednią z powtórzeniami, seriami i przerwami, a pochodne mówią tylko, co się powtarza: odcinki o jednej intensywności albo odcinki, z których każdy ma własną. Obciążenie serii rozgrzewkowej ma cztery rodzaje, bo tak zapisują je plany. Kod do wysyłania to metoda szablonowa: klasa bazowa zna kompresję, sumę kontrolną i wszystkie błędy wklejania, a pochodne mówią tylko, co kod zawiera (typ `T`) i jak nazwać błąd. Dzięki temu wyniki korzystają z formatu sprawdzonego na planach. Powody, dla których tętnu z pliku nie można ufać, to klasa zapieczętowana: każdy niesie własne liczby, a kompilator nie przepuści ekranu, który o którymś zapomni. Suma powtórzeń dziedziczy strony, przerwy i ciężar, a sama odpowiada tylko na pytanie, kiedy ćwiczenie jest skończone. Raport to też metoda szablonowa: tytuł, komentarz, podpis i kolejność wiadomości są w klasie bazowej, a pochodna podaje akapity i części obrazu. |
| **Polimorfizm** | `OneRepMaxModel` → `ClassicModel`, `ExperimentalModel` ([strength_model.dart](lib/domain/strength_model.dart)), używane w `ModelComparison` i w [exercise_progress_screen.dart](lib/ui/exercise_progress_screen.dart); `RampLoad.weightFor` wywoływane w `RampUp.weightsFor` ([ramp_up.dart](lib/domain/ramp_up.dart)); `Exercise.goal`, `measure`, `countdown`, `pace` używane w [exercise_page.dart](lib/ui/widgets/exercise_page.dart) i [set_form.dart](lib/ui/widgets/set_form.dart); `Exercise.goalMax` w `TrainingHistory` ([progress.dart](lib/domain/progress.dart)); `Exercise.copyWith` w `LighterWeek.lighten` ([lighter_week.dart](lib/domain/lighter_week.dart)); `Exercise.changedBy` w `Exercise.inWeek` ([exercise.dart](lib/domain/exercise.dart)); `Exercise.targetFor`, `loadAfter` i `leadsProgress` w [session_screen.dart](lib/ui/session_screen.dart), [exercise_page.dart](lib/ui/widgets/exercise_page.dart) i [progression.dart](lib/domain/progression.dart); `Technique.isFull` i `halved` w [special_exercise.dart](lib/domain/special_exercise.dart) i [lighter_week.dart](lib/domain/lighter_week.dart); `SetPattern.layout`, `withSets` i `isComparableWith` w [exercise.dart](lib/domain/exercise.dart); `Exercise.isComplete` w [workout_session.dart](lib/domain/workout_session.dart); `HeartRateOverlay.beatsAt` i `describe` w [heart_rate_overlay_chart.dart](lib/ui/recording/heart_rate_overlay_chart.dart); `Report.parts` i `paragraphs` w [report_card.dart](lib/ui/recording/report_card.dart) i [report_screen.dart](lib/ui/recording/report_screen.dart); `ProtocolPart.steps`, `halved` i `notation` w [endurance_protocol.dart](lib/domain/endurance_protocol.dart); `PartDraft.read` i `name` w [protocol_draft.dart](lib/domain/protocol_draft.dart) i [part_card.dart](lib/ui/protocol/part_card.dart) | Porównanie trafności pyta oba modele o stan siły (`stateAt`) przez wspólny interfejs, a ustawienia zwracają wybrany model (`AppSettings.oneRepMaxModel`), więc trzeci model wystarczy dopisać jako kolejną klasę. Każdy rodzaj obciążenia sam wylicza swój ciężar. Strona ćwiczenia działa na typie `Exercise` i dobiera pola formularza oraz tarczę odliczania bez sprawdzania klasy. Podpowiedź skoku ciężaru pyta ćwiczenie o górną granicę celu, nie wiedząc, czy to powtórzenia, sekundy czy długości toru. Lżejszy tydzień zmienia liczbę serii i RIR przez `copyWith`, a każda klasa pochodna sama tworzy swoją kopię z powtórzeniami, czasem albo długościami toru. Tak samo ćwiczenie w kolejnym tygodniu bloku: plan pyta o postać na dany tydzień (`inWeek`), a klasa wie, czy zmiana dotyczy powtórzeń, czasu, techniki czy interwałów. `changedBy` to metoda szablonowa: klasa bazowa odrzuca zmianę części celu, której ćwiczenie nie ma (`goalParts`), a pochodna tylko ją wprowadza. Asystent i ekran treningu pytają ćwiczenie, która seria decyduje o progresji i z jakim ciężarem zrobić następną, więc nie wiedzą o top secie. Ćwiczenie samo pyta o to układ serii: `layout` podaje kolejne serie z ich miejscem i procentem, więc ekran treningu i historia obsługują piramidę tym samym kodem co top set z lżejszymi seriami. Sesja nie liczy serii, tylko pyta ćwiczenie, czy jest skończone (`isComplete`), dlatego suma powtórzeń może trwać dowolną liczbę serii. Technika sama mówi, kiedy seria wyszła w całości i jak wygląda jej połowa. Klasa jest `sealed`, więc o nowym rodzaju kompilator przypomni tam, gdzie trzeba go obsłużyć: w zapisie do pliku i w kreatorze. Tak samo element protokołu: pytany o odcinki, połowę pracy i zapis odpowiada każdy po swojemu, więc odliczanie, lżejszy tydzień, kod planu i analiza tętna nie wiedzą, czy to piramida, czy zmienne tempo. Wykres czasu (`TimeChart`) rysuje dowolną wielkość, bo pyta oś o zakres, podpisy i linie siatki: tętno ma na nich granice stref, a tempo rośnie w stronę krótszego czasu. `JsonStore` ma osobną klasę na każde miejsce zapisu, np. `JsonFileStore` na Androidzie i Windows oraz `IndexedDbStore` w przeglądarce ([indexed_db_store.dart](lib/data/indexed_db_store.dart)); `SpareStore` ([spare_store.dart](lib/data/spare_store.dart)) też jest miejscem zapisu, ale owija dwa inne i przy błędzie pierwszego używa drugiego, więc repozytorium historii nie wie o zapasie. Wszystkie przechodzą te same testy ([json_store_contract.dart](test/data/json_store_contract.dart)), a właściwą wybiera import warunkowy w [app_stores.dart](lib/data/app_stores.dart), bez sprawdzania platformy w kodzie. |
| **Kompozycja** | `TrainingPlan` → `PlanBlock` → `Workout` → `WorkoutStep` → `Exercise` ([workout.dart](lib/domain/workout.dart)), `SpecialExercise` → `Technique` ([special_exercise.dart](lib/domain/special_exercise.dart)), `StrengthExercise` → `SetPattern` → `PatternSet` ([set_pattern.dart](lib/domain/set_pattern/set_pattern.dart)), `EnduranceProtocol` → `ProtocolPart` → `SegmentLength` ([endurance_protocol.dart](lib/domain/endurance_protocol.dart)), `ProtocolDraft` → `WeeklyDraft` → `PartDraft` → `SegmentDraft` → `LengthCell` ([protocol_draft.dart](lib/domain/protocol_draft.dart)), `CountdownController` → `Countdown` ([countdown_controller.dart](lib/ui/countdown_controller.dart)), repozytoria → `JsonStore` ([json_store.dart](lib/data/json_store.dart)), `IndexedDbStore` → `BrowserDatabase`, `ProgressionAdvisor` → `OneRepMaxModel` ([progression.dart](lib/domain/progression.dart)), `RecordingAnalysis` → `HeartRateAnalysis`, `Efficiency`, `Elevation`, `Terrain`, `AerobicCapacity`, `BestEfforts` ([recording_analysis.dart](lib/domain/recording/recording_analysis.dart)), `WorkoutScheme` → `EnduranceProtocol` ([workout_scheme.dart](lib/domain/recording/workout_scheme.dart)), `WorkoutSeries` → `RecordingAnalysis`, `SeriesTrend` → `Trend` ([trend.dart](lib/domain/trend.dart)), `WorkoutSeries` i `RecordingComparison` → `AlignedRecordings` ([aligned_recordings.dart](lib/domain/recording/aligned_recordings.dart)) | Plan składa się z bloków, blok z treningów, a trening z ćwiczeń, tak jak w prawdziwym planie. Technika jest częścią ćwiczenia, a nie jego podklasą: serie, długie przerwy, strony i ciężar ma ćwiczenie, a technika zna tylko wnętrze serii. Dzięki temu nowa technika to jedna klasa, a plan, historia i przebieg treningu zostają bez zmian. Układ serii też jest częścią ćwiczenia, bo piramida to zwykłe ćwiczenie siłowe, które ma tylko inaczej rozłożony ciężar. EMOM i powtórzenia na czas korzystają z gotowego `EnduranceProtocol`, więc prowadzi je ten sam zegar co interwały. Część główna to lista elementów, więc piramida po interwałach nie potrzebuje osobnej klasy, a `IntervalPart` opisuje i piramidę (kilka długości), i serie interwałów (powtórzone powtórzenia). Szkic z komórkami ma ten sam podział co protokół, więc ten sam kreator (`ProtocolEditor`) układa trening w planie i schemat w analizie pliku. Kontroler zawiera odliczanie, zamiast po nim dziedziczyć, dzięki czemu logika czasu nie zależy od Fluttera. Bezpieczny zapis jest w jednej klasie na platformę, z której korzystają plany, historia, trening w toku i ustawienia; w przeglądarce pięć magazynów dzieli jedną bazę. `BackupService` korzysta z tych samych repozytoriów co ekrany, więc kopia nie potrzebuje własnego dostępu do plików. Asystent progresji dostaje model 1RM z ustawień zamiast go wybierać, więc te same reguły działają z modelem klasycznym i eksperymentalnym, a w testach z modelem o znanych wynikach. Analiza pliku z zegarka składa się z części liczonych dopiero wtedy, gdy ekran ich potrzebuje, a części bez danych po prostu nie ma. Seria treningów nie liczy niczego od nowa: pyta gotowe analizy o te same liczby, które widać przy pojedynczym pliku, więc oba ekrany nie mogą się rozejść. Schemat to protokół z nazwą, więc narzucenie go zapisowi używa tego samego dopasowania co trening zrobiony samym zegarkiem. |
| **Obsługa błędów** | `AppException` → `ValidationException` (`CellException`), `SessionStateException`, `StorageException` ([errors.dart](lib/domain/errors.dart)) | Każdy błąd ma komunikat dla użytkownika. Formularz pokazuje go przy polach, a [async_content.dart](lib/ui/widgets/async_content.dart) z przyciskiem ponowienia. Kreator nie ma własnych reguł: pokazuje przy polach komunikaty warstwy domenowej. Błąd jednej komórki to osobny rodzaj błędu danych: komunikat stoi pod tą komórką, więc karta, na której ona leży, już go nie powtarza. Nieudany zapis można ponowić bez utraty danych. Trening w toku odtwarza się tymi samymi metodami co w trakcie ćwiczenia (`logSet`), więc zapis łamiący zasady treningu zostaje odrzucony ([session_json.dart](lib/data/session_json.dart)). Błąd odczytu jednego wpisu to `DamagedEntry`, a nie błąd całej listy: pozostałe się wczytują, a o uszkodzonym mówi osobna karta ([damage_notice.dart](lib/ui/widgets/damage_notice.dart)). |

## Rejestr użycia LLM

Kod wygenerował Claude na podstawie wymagań i planów treningowych autora. Wpisy
podają, jak sprawdzono działanie. Własne zmiany i przegląd kodu autor dopisuje
na bieżąco.

| Plik / fragment | Narzędzie | Do czego użyto i jak zweryfikowano |
|---|---|---|
| `lib/domain/` | Claude | Kod wygenerowany w całości, użyty bez zmian. Sprawdzony testami jednostkowymi z `test/domain/`, w tym przypadkami brzegowymi i błędnymi danymi. |
| `lib/data/` | Claude | Kod wygenerowany w całości, użyty bez zmian. Sprawdzony testami z `test/data/`, w tym na uszkodzonych plikach. Zachowanie przerwanego treningu i kopię zapasową zaproponował Claude, a autor zdecydował o ich dodaniu. |
| `lib/ui/`, `lib/main.dart` | Claude | Kod wygenerowany w całości, użyty bez zmian. Sprawdzony testami z `test/ui/` i przejściem treningu w uruchomionej aplikacji. Autor sprawdził ręcznie paczkę v0.0.1 na Windows: odliczanie, zapis serii, przerwę i historię po ponownym uruchomieniu. |
| wygląd: `lib/ui/theme.dart`, `lib/ui/palette.dart`, `lib/ui/widgets/` | Claude | Autor wybrał kierunek z trzech zestawów makiet, zdecydował o wielkości cyfr i działaniu przerwy oraz zaproponował wybór motywu i kolorów. Kontrast każdego połączenia motywu z kolorem sprawdza `test/ui/theme_test.dart`, a układ na małym ekranie `test/ui/app_test.dart`. |
| `lib/ui/editor/` | Claude | Kreator wygenerowany w całości, użyty bez zmian. Sprawdzony testami z `test/ui/editor_test.dart` i wpisaniem treningu z prawdziwego planu w uruchomionej aplikacji. Autor testował ręcznie paczki v0.1.1 i v0.1.4 i zgłosił uwagi, z których powstały: odczyt tabeli wklejonej wprost z planu, superserie, przerwa między stronami, poprawka błędu RIR, usuwanie wszystkich ćwiczeń i osobny zapis każdej strony z wyborem strony początkowej. |
| postępy i narzędzia: `lib/domain/progress.dart`, `lib/ui/progress_tab.dart`, `lib/ui/exercise_progress_screen.dart`, `lib/ui/tools_tab.dart`, `lib/ui/one_rep_max_screen.dart` | Claude | Zasady ustalił autor w dwóch ankietach: porównanie z treningiem o tym samym zapisie serii, skok ciężaru przy górnej granicy zakresu i RIR nie niższym niż w planie, skok ustawiany w kreatorze, wykres największego ciężaru i 1RM, tylko usuwanie treningów z historii, układ zakładek oraz zakładka Narzędzia z kalkulatorem 1RM poza ekranem treningu. Wzór Epleya z doliczonym RIR i podpowiedź ciężaru rozgrzewki zaproponował Claude. Autor odrzucił liczenie 1RM w podciąganiu z samego obciążenia i ustalił w trzeciej ankiecie zasady masy ciała: wpis na początku treningu z takim ćwiczeniem, ostatnia masa, gdy nie poda nowej, przełącznik w kreatorze, największy ciężar z masą ciała i wykres masy ciała. Sprawdzone testami z `test/domain/progress_test.dart`, `test/ui/app_test.dart` i `test/ui/tools_test.dart` oraz w uruchomionej aplikacji na historii z pięciu tygodni. |
| udostępnianie: `lib/data/plan_share.dart`, `lib/ui/share_plan_screen.dart`, `lib/ui/paste_code_screen.dart` (do 0.3.2 `import_plan_screen.dart`), `lib/ui/text_sharing.dart` | Claude | Autor wybrał w ankiecie długi kod do wklejenia zamiast krótkiego kodu z serwerem, plan od trenera bez edycji z aktualizacją do nowszej wersji, udostępnianie całego planu i podpis trenera. Format kodu (zlib, base64url, kropka na końcu) zaproponował Claude po zmierzeniu przykładowych planów; kod QR odrzucono, bo większy plan ledwo mieści się w największym kodzie. Sprawdzone testami z `test/data/plan_share_test.dart` i `test/ui/sharing_test.dart` oraz w dwóch uruchomionych aplikacjach przez prawdziwy schowek. |
| uwagi z testów 0.1.6 i 0.1.7: `lib/domain/exercise_blocks.dart`, `lib/domain/ramp_up.dart`, `lib/ui/widgets/progress_chart.dart`, `lib/ui/widgets/ramp_up_card.dart` | Claude | Autor przetestował 54 z 61 punktów listy testów (resztę na telefonie) i zgłosił: kolor bieżącego ćwiczenia na pasku, kolejność i różnicę serii w superserii, procenty rozgrzewki od masy ciała z obciążeniem (poniżej masy ciała „masa ciała” wybrał w ankiecie) i dokładną wartość punktu na wykresie. Claude dodał odrzucanie treningu w toku zapisanego w starej kolejności superserii. |
| model 1RM: `lib/domain/strength_model.dart`, ustawienia modelu w `lib/domain/app_settings.dart` i `lib/ui/settings_screen.dart`, pasmo na wykresie w `lib/ui/widgets/progress_chart.dart`, `lib/ui/widgets/model_comparison_card.dart` | Claude | Pomysł modelu, który bierze pod uwagę serie w różnych zakresach powtórzeń, zgłosił autor. Claude przejrzał badania (metaanalizy liczby powtórzeń przy % 1RM, trafności RIR, autoregulacji, taperu, powtarzalności testu 1RM), opisał je w dokumencie z propozycją i sprawdził model w symulacji w Pythonie; dwie prace, których nie mógł otworzyć, autor dostarczył w PDF. Autor ustalił: model klasyczny domyślnie, eksperymentalny do włączenia w ustawieniach, poprawka RIR +1 z możliwością zmiany. Sprawdzone testami z `test/domain/strength_model_test.dart` (odtworzenie znanej krzywej i 1RM z danych syntetycznych, przerwa, poprawka RIR, porównanie modeli), `test/ui/settings_screen_test.dart`, `test/ui/app_test.dart` oraz w uruchomionej aplikacji na historii z 11 tygodni. |
| asystent progresji: `lib/domain/progression.dart`, tryb w `lib/domain/exercise.dart`, przełączniki w `lib/ui/settings_screen.dart` i `lib/ui/editor/plan_editor_screen.dart`, podpowiedź w `lib/ui/widgets/exercise_page.dart` | Claude | Zasady opisał Claude w dokumencie z badaniami, a autor ustalił 21 grudnia: tryb z szerokości zakresu z wyborem w kreatorze, dwa skoki tylko przy dużym zapasie, osobny przełącznik każdego asystenta w ustawieniach i decyzja trenera w planie. Sprawdzone testami z `test/domain/progression_test.dart`, `test/ui/app_test.dart`, `test/ui/editor_test.dart` i `test/ui/settings_screen_test.dart` oraz w uruchomionej aplikacji na historii z czterech tygodni. |
| asystent 0.2.2: `lib/domain/set_correction.dart`, `lib/domain/assistant_signals.dart`, `lib/domain/lighter_week.dart`, `lib/domain/training_break.dart`, AMRAP i izolacja w `lib/domain/exercise.dart`, `lib/ui/widgets/signal_card.dart`, `lib/ui/widgets/lighter_week_note.dart` | Claude | Zasady ustalił autor w dwóch ankietach 21 grudnia: próg korekty (po 1. serii różnica RIR co najmniej 1, potem co najmniej 2), korekta jako przycisk bez wpisywania, AMRAP jako „A” w zapisie RIR, cztery sygnały tylko na podsumowaniu, własna zasada powrotu po przerwie (5% po tygodniu, +2,5% za każdy kolejny tydzień, liczone od ostatniego treningu w ogóle) i lżejszy tydzień z przycisku (serie o połowę, najmniej 2, RIR +2, bez izolacji). Claude dobrał progi zastoju (4 tygodnie, poniżej 1%), spadku (dwa treningi, 5%) i kalibracji (co najmniej 3 serie do upadku, zmiana o co najmniej 1), górną granicę 30% po przerwie i to, że lżejszy tydzień nie zmienia planu od trenera. Sprawdzone testami z `test/domain/set_correction_test.dart`, `assistant_signals_test.dart`, `lighter_week_test.dart`, `training_break_test.dart`, `progression_test.dart`, `test/ui/app_test.dart` i `test/ui/editor_test.dart` oraz w uruchomionej aplikacji na historii z pięciu tygodni. Przy tym Claude znalazł i poprawił błąd: strona treningu i podsumowania tworzyła trening przy każdym przebudowaniu, np. po zmianie ustawień. |
| data testu i taper 0.2.3: `lib/domain/strength_test.dart`, `lib/domain/taper.dart`, `lib/domain/test_prediction.dart`, `lib/domain/workout_variant.dart`, prognoza w `lib/domain/strength_model.dart`, `lib/ui/widgets/test_card.dart`, `lib/ui/editor/test_day_form_screen.dart` | Claude | Autor ustalił w dwóch ankietach: taper wbudowany do wyboru przez trenera (7 albo 14 dni) albo własny, osobno od przełącznika asystenta, kilka dat testu w planie, cztery rodzaje testu, ekran podejść w dniu testu i prognozę z kierunkiem na karcie planu i w Postępach. Przed pisaniem autor poprosił o sprawdzenie taperu w badaniach: Claude przejrzał przegląd badań nad trójbojem, przegląd systematyczny praktyk zawodników, badania eksperymentalne i dane z zawodów ([docs/taper-przeglad-badan.md](docs/taper-przeglad-badan.md) i sekcja w dokumencie „Model 1RM i asystent progresji”), co zmieniło projekt: od razu ok. połowa serii także w 14 dniach, ten sam RIR zamiast +2, ostatnie 2 dni wolne. Claude dobrał rozgrzewkę przed podejściami, korektę podejść po wpisanym RIR i próg kierunku (4%, z wyboru autora). Sprawdzone testami z `test/domain/strength_test_test.dart`, `taper_test.dart`, `test_prediction_test.dart`, `test/data/plan_repository_test.dart`, `test/ui/app_test.dart` i `test/ui/editor_test.dart` oraz w uruchomionej aplikacji. |
| wersja w przeglądarce: `lib/data/json_store.dart`, `lib/data/indexed_db_store.dart`, `lib/data/app_stores*.dart`, `lib/ui/browser*.dart`, `lib/ui/widgets/install_hint.dart`, `web/`, `tool/service_worker.dart`, zadania `web` i `pages` w `.github/workflows/` | Claude | Wersję w przeglądarce na iPhone'a jako następny krok po asystencie ustalił autor, gdy testował 0.2.3. Claude dobrał rozwiązania: zapis w IndexedDB za wspólnym interfejsem z plikami, własny service worker (Flutter od 3.41 nie tworzy go sam), silnik w paczce zamiast z serwerów Google, dźwięk odblokowywany dotknięciem (wymóg Safari), kopia przez okno „Udostępnij” i hosting na GitHub Pages. Ograniczenia Safari (wibracja, wyciszenie, niewygaszanie ekranu w aplikacji z ekranu początkowego, 7 dni przechowywania danych strony) sprawdził w zgłoszeniach WebKit i dokumentacji MDN. Sprawdzone testami z `test/data/json_store_contract.dart` (te same dla plików i IndexedDB), `test/browser/` w Chrome, `test/tool/service_worker_test.dart` i `test/ui/install_hint_test.dart` oraz w Chrome bez okna, w rozmiarze iPhone'a: zapis planu, ponowne uruchomienie, otwarcie z wyłączonym serwerem, trening z odliczaniem (trzy piknięcia, blokada ekranu), powrót do treningu po odświeżeniu, kopia zapasowa pobrana i wczytana w drugim profilu, kod planu przez schowek i aktualizacja do nowej wersji przy drugim otwarciu. Na prawdziwym iPhonie nie była sprawdzana. |
| poprawki 0.3.1: `lib/data/spare_store.dart`, `lib/data/local_storage_store.dart`, `lib/data/indexed_db_store.dart`, `lib/data/backup.dart`, `lib/ui/widgets/day_builder.dart`, `lib/ui/widgets/damage_notice.dart`, `lib/ui/session_screen.dart` i drobne zmiany w innych plikach | Claude | Autor zlecił przegląd kodu pod kątem błędów, a potem poprawienie wszystkich znalezionych wraz z testami. Claude znalazł 21 błędów i odtworzył je testami, zanim je poprawił. Najważniejsze: kod planu gubił testy i ustawienie asystenta, Safari mogło zerwać połączenie z bazą na stałe, taper i dzień testu nie zmieniały się w aplikacji otwartej przez noc, lżejszy tydzień zaniżał podpowiedzi przy 1–2 seriach, a zmiana nazwy ćwiczenia psuła test. Każda poprawka ma test w `test/data/`, `test/domain/`, `test/ui/` albo `test/browser/`. Zerwanie bazy w trakcie treningu sprawdzone też w Chrome bez okna: seria zapisana po zerwaniu wróciła po ponownym otwarciu strony. |
| ulga po przerwie w 0.3.1: `lib/domain/comeback.dart`, `lib/domain/todays_workout.dart`, `lib/domain/progression.dart`, `lib/domain/set_correction.dart`, `lib/domain/assistant_signals.dart`, `lib/ui/workout_preview_screen.dart` | Claude | Zasadę podał autor: ulga maleje najwyżej o 5% na tydzień, np. −17,5%, −12,5%, −7,5%, −2,5% i powrót do pełnych ciężarów. Przed pisaniem poprosił Claude o opinię; Claude porównał zasadę z badaniami nad przerwą w treningu siłowym (McMaster 2013, Halonen 2024, streszczenia) i wytycznymi NSCA i CSCCa. Zaproponował liczenie od ciężarów sprzed przerwy, wstrzymaną progresję, korektę tylko w dół, sygnały bez tych tygodni, sumowanie przerw i mniej serii w pierwszym tygodniu, a autor to zatwierdził. Przy pisaniu Claude dodał dwie zasady: pełny ciężar wzięty mimo ulgi ją kończy, a szacunek 1RM pomija treningi z ulgą. Sprawdzone testami z `test/domain/comeback_test.dart`, `progression_test.dart`, `set_correction_test.dart`, `assistant_signals_test.dart` i `test/ui/workouts_tab_test.dart` oraz w uruchomionej aplikacji na historii z przerwą 43 dni. |
| 0.3.2: `lib/domain/language.dart`, `lib/domain/plates.dart`, `lib/domain/countdown.dart`, `lib/ui/signal_player.dart`, `lib/ui/plate_calculator_screen.dart`, `lib/ui/widgets/countdown_dial.dart`, `assets/plans/english.json` i angielskie teksty w całym `lib/` | Claude | Autor zgłosił: angielską wersję, odliczanie przed ćwiczeniem na czas (domyślnie 10 s, do zmiany), kalkulator talerzy ze sztangami 10, 15, 20 i 25 kg oraz za mały odstęp między tytułem a opisem w ustawieniach. Claude zaproponował: czas przygotowania zapamiętany dla ćwiczenia, dźwięki ostatnich trzech sekund i startu, odznaczanie brakujących talerzy, język z telefonu z wyborem w ustawieniach oraz obie wersje tekstu obok siebie w kodzie. Tłumaczenie wygenerował Claude; test przechodzi po angielskich ekranach i szuka polskich tekstów. Sprawdzone testami oraz w uruchomionej aplikacji i w Chrome, także bez internetu. Kod dźwięków na Androida skompiluje dopiero GitHub przy wydaniu, bo serwer z narzędziami odmawiał pobrania w czasie pracy. |
| wyniki dla trenera 0.3.3: `lib/domain/trainer_results.dart`, `lib/domain/training_week.dart`, `lib/domain/week_results.dart`, `lib/domain/result_sharing.dart`, `lib/domain/skipped_workout.dart`, `lib/domain/client.dart`, `lib/data/share_code.dart`, `lib/data/results_share.dart`, `lib/data/client_repository.dart`, `lib/ui/send_results_screen.dart`, `lib/ui/clients_tab.dart`, `lib/ui/client_screen.dart`, `lib/ui/paste_code_screen.dart`, `lib/ui/widgets/week_ready_card.dart` | Claude | Wariant bez serwera zaproponował Claude w analizie panelu trenerskiego, a autor go wybrał i ustalił zasady: wysyłka raz w tygodniu, po ostatnim przewidzianym treningu albo po jego dniu, i przycisk, który czeka w zakładce Treningi; tylko treningi z planów od trenera; podsumowanie tygodnia z komentarzami i powodem opuszczonego treningu (choroba, brak czasu, zmęczenie, własny); komentarz także od razu po treningu; zakładka Podopieczni włączana w ustawieniach. Claude dodał do tego dzień tygodnia w kreatorze (bez niego aplikacja nie zna ostatniego dnia), osobną zgodę na masę ciała, rozpoznawanie osoby po losowym identyfikatorze, zasady przy zmianie planu, teście i przerwie dłuższej niż 4 tygodnie oraz łączenie wyników wysłanych dwa razy. Sprawdzone testami z `test/domain/trainer_results_test.dart`, `client_test.dart`, `result_sharing_test.dart`, `training_week_test.dart`, `test/data/results_share_test.dart`, `client_repository_test.dart`, `test/ui/results_test.dart` i `clients_test.dart`, 19 celowo wprowadzonymi błędami (testy wykryły każdy), aktualizacją bazy w Chrome z wersji 0.3.2 oraz przejściem od wysłania do wklejenia w dwóch uruchomionych aplikacjach. Okno „Udostępnij” sprawdzone w Chrome z atrapą, na prawdziwym iPhonie jeszcze nie. |
| tygodnie planu 0.3.4: `lib/domain/plan_block.dart`, `lib/domain/plan_schedule.dart`, `lib/domain/idle_weeks.dart`, `lib/domain/week_agenda.dart`, `lib/domain/week_change.dart`, `lib/domain/workout_origin.dart`, `lib/data/week_json.dart`, `lib/ui/editor/block_editor_screen.dart`, `lib/ui/editor/week_change_dialog.dart`, `lib/ui/widgets/plan_week_card.dart`, `lib/ui/widgets/workout_cards.dart` | Claude | Zasady ustalił autor w ankiecie z 23 grudnia: bloki z nazwą, liczbą tygodni i własnymi treningami, nowy blok jako kopia poprzedniego, deload jednym przyciskiem, co może się zmieniać co tydzień, początek w poniedziałek wybrany przez podopiecznego, pytanie po tygodniu bez treningu (powtórzyć czy iść dalej) z przesunięciem testu, dzisiejsze treningi na górze i „Poprzednio” przy tym samym zakresie powtórzeń. Claude dodał do tego test przypięty do tygodnia planu albo do stałej daty, początek ustawiany pierwszym treningiem, gdy nikt go nie wybierze, i to, że nowy blok po deloadzie kopiuje ostatni zwykły blok. Sprawdzone testami z `test/domain/plan_schedule_test.dart`, `training_plan_test.dart`, `test/data/plan_share_test.dart` i `test/ui/plan_weeks_test.dart` oraz w uruchomionej aplikacji na czterech przygotowanych planach (przed startem, w trakcie, z opuszczonym tygodniem i po końcu). |
| trening wytrzymałościowy 0.3.4: `lib/domain/endurance_*.dart`, `lib/domain/intensity.dart`, `lib/domain/protocol_*.dart`, `lib/domain/weekly_intervals.dart`, `lib/domain/heart_rate_zones.dart`, `lib/domain/stair_machine.dart`, `lib/data/endurance_json.dart`, `lib/ui/editor/endurance_form_screen.dart`, `lib/ui/protocol_controller.dart`, `lib/ui/heart_rate_screen.dart`, `lib/ui/interval_timer_screen.dart`, `lib/ui/endurance_progress_screen.dart`, `lib/ui/widgets/endurance_*.dart`, `lib/ui/widgets/protocol_*.dart` | Claude | Autor wybrał w tej samej ankiecie rodzaje protokołów (każdy z rozgrzewką i rozchodzeniem), sprzęt, sposoby podania intensywności, strefy tętna, zapis jednej prędkości i RPE na cały protokół, lżejszy tydzień z połową pracy, wykresy, minutnik w Narzędziach oraz dwa kolory (#C4A484, #7B8108); poprosił też o przewyższenie na schodach, w tym na Technogym Excite Climb 1000. Claude dobrał zapis protokołu czytany w obu językach, wklejanie całego wiersza z PDF, różne dźwięki wysiłku i przerwy, doganianie czasu po zamknięciu aplikacji i cztery pozostałe kolory. Tempo i wysokość stopni schodów pochodzą ze stron producentów i sklepów; [docs/schody-przewyzszenie.md](docs/schody-przewyzszenie.md) mówi, co jest potwierdzone, a co przyjęte. Sprawdzone testami z `test/domain/protocol_notation_test.dart`, `weekly_intervals_test.dart`, `protocol_run_test.dart`, `endurance_exercise_test.dart`, `endurance_progress_test.dart`, `test/data/endurance_json_test.dart` i `test/ui/endurance_test.dart`, na protokole przepisanym z planu autora, w uruchomionej aplikacji i w Chrome (plan z kodu, protokół z dźwiękami, powrót po odświeżeniu strony, praca bez internetu). Z 34 błędów wprowadzonych celowo w kodzie 0.3.4 testy wykryły 25; dla siedmiu Claude dopisał testy, a przy dwóch usunął zbędny kod. |
| tętno 0.3.5: `lib/data/fit_reader.dart`, `lib/data/heart_rate_json.dart`, `lib/domain/heart_rate_track.dart`, `lib/domain/heart_rate_analysis.dart`, `lib/ui/heart_rate_analysis_screen.dart`, `lib/ui/widgets/heart_rate_*.dart`, `lib/ui/widgets/interval_heart_rate_cards.dart` | Claude | Autor opisał funkcję: plik `.fit` z Garmin Connect dołączany po treningu i w Postępach, a u trenera średnie, maksymalne i najniższe tętno interwału, tempo spadku w przerwie, dryf i analiza wykresu. W ankiecie z 23 grudnia wybrał tętno w cotygodniowym kodzie, skrót dla podopiecznego i cztery dodatki: czas powyżej 90% tętna maksymalnego, interwały nałożone na siebie, porównanie z poprzednim razem i obciążenie treningu. Claude dobrał definicje wskaźników z literatury ([docs/analiza-tetna.md](docs/analiza-tetna.md) mówi, co jest z badań, co z praktyki trenerskiej, a co przyjęte) i dodał czas w zaplanowanej strefie, pracę na jedno uderzenie serca, wybór treningu do porównania, ponowne wysłanie tygodnia po dołączeniu pliku oraz to, że poprawka stref od trenera zostaje, dopóki podopieczny ich nie zmieni. Odczyt plików porównany z biblioteką python-fitparse na 41 prawdziwych plikach z zegarków i liczników: 35 zgodnych sekunda po sekundzie, pozostałych sześciu biblioteka nie czyta. Sprawdzone testami z `test/data/fit_reader_test.dart`, `heart_rate_json_test.dart`, `test/domain/heart_rate_track_test.dart`, `heart_rate_analysis_test.dart`, `completed_workout_test.dart`, `test/ui/heart_rate_test.dart` i `heart_rate_chart_test.dart`, w uruchomionej aplikacji na symulowanym tętnie i w Chrome (zły plik, plik z innego dnia, ZIP, odświeżenie strony). Z 48 błędów wprowadzonych celowo testy wykryły 43, a dla pozostałych pięciu Claude dopisał testy. |
| analiza plików 0.3.6: `lib/domain/recording/`, `lib/domain/time_range.dart`, `lib/ui/recording/`, `lib/ui/widgets/time_chart.dart`, `lib/ui/widgets/chart_axis.dart`, `lib/ui/widgets/comparison_table.dart`, odczyt wszystkich pomiarów w `lib/data/fit_reader.dart` | Claude | Autor zlecił samodzielne narzędzie i w ankiecie z 23 grudnia wybrał: tempo, moc, kadencję z techniką biegu i wysokość z trasą bez mapy, interwały znajdowane przez program albo z wpisanego protokołu (bez okrążeń zegarka), analizę, która po wyjściu znika, porównanie dwóch plików, najlepsze odcinki, raport jako tekst albo obraz i korektę zapisu. Dostarczył też 12 własnych treningów na schodach; Claude sprawdził na nich szukanie interwałów, a pliki i dane z nich nie trafiły do repozytorium. Claude dobrał algorytmy, progi i wzory ([docs/analiza-fit.md](docs/analiza-fit.md) mówi, co jest z badań, a co przyjęte) i dodał: oddechy, tempo przeliczone na płaski teren, poprawkę kroków policzonych podwójnie, wniosek w porównaniu i raport bez trasy. Odczyt porównany z biblioteką python-fitparse, moc znormalizowana i przewyższenie z wartościami z urządzeń, a najlepsze odcinki z osobnym rachunkiem w Pythonie. Sprawdzone testami z `test/domain/recording/`, `test/data/fit_recording_test.dart`, `test/ui/recording_*_test.dart`, `comparison_*_test.dart`, `report_screen_test.dart` i `font_test.dart`, w uruchomionej aplikacji i w Chrome na prawdziwych plikach. Z 91 błędów wprowadzonych celowo testy wykryły 66, a dla pozostałych 25 Claude dopisał testy. |
| techniki specjalistyczne i trening z zegarka 0.3.7: `lib/domain/technique/`, `lib/domain/special_exercise.dart`, `lib/domain/split_set_result.dart`, `lib/domain/back_off.dart`, `lib/domain/side_sets.dart`, `lib/domain/watch_workout.dart`, dopasowanie w `lib/domain/recording/protocol_fitting.dart`, `lib/data/technique_json.dart`, `lib/ui/editor/special_*.dart`, `lib/ui/set_parts_controller.dart`, `lib/ui/watch_workout_screen.dart`, `lib/ui/widgets/set_parts_view.dart`, `clocked_set_view.dart`, `split_set_form.dart` | Claude | Autor zaproponował przycisk „Specjalistyczne” z układem przycisków oraz dwie techniki, klaster i AMRAP na czas z przygotowaniem jak w statyce, a z listy pomysłów Claude'a wybrał powtórzenia na czas w jednej serii, drop set, rest-pause / myo-reps, top set z lżejszymi seriami i EMOM; ustalił też, że klaster zapisuje się raz, po całej serii. Różna liczba serii na stronę i wpisanie treningu zrobionego samym zegarkiem były na liście z wcześniejszych wersji. Claude dobrał resztę: techniki nie wchodzą do szacunku 1RM ani do sygnałów, o ciężarze top setu decyduje tylko ciężka seria, a ciężar lżejszych liczy się z najcięższej serii dnia, w lżejszym tygodniu technika traci serie, a nie ciężar, AMRAP na czas porównuje tylko próby z tym samym czasem, a plan szuka swojego miejsca na wykresie z zegarka. Zasady i liczby na start porównał ze streszczeniami badań ([docs/techniki-specjalistyczne.md](docs/techniki-specjalistyczne.md)). Sprawdzone testami z `test/domain/technique_test.dart`, `special_exercise_test.dart`, `split_set_result_test.dart`, `back_off_test.dart`, `side_sets_test.dart`, `watch_workout_test.dart`, `test/ui/special_techniques_test.dart` i `watch_workout_test.dart` oraz w uruchomionej aplikacji. Dopasowanie protokołu Claude sprawdził też na prywatnych plikach autora (nie ma ich w repozytorium): plan 4 × 4 min trafił w swoje miejsce we wszystkich siedmiu treningach z tym protokołem. |
| rozbudowana analiza plików 0.3.8: `lib/domain/recording/workout_scheme.dart`, `workout_series.dart`, `heart_rate_doubts.dart`, `heart_cost.dart`, `aerobic_capacity.dart`, `terrain.dart`, `lib/domain/trend.dart`, zmiany w `lib/data/fit_reader.dart`, `lib/domain/heart_rate_analysis.dart` i `lib/domain/recording/`, `lib/ui/recording/` (`scheme_*.dart`, `series_*.dart`, `parts_card.dart`, `climbs_card.dart`, `heart_cost_card.dart`, `capacity_card.dart`, `correction_notes.dart`, `recording_choice_screen.dart`), `lib/ui/widgets/numbers_table.dart`, `interval_response_card.dart` | Claude | Autor po testach 0.3.6 zgłosił brak tętna przy wskazanej chwili i poprosił o narzucanie schematu treningu (podał układ norweskiego 4 × 4), o dokładniejsze porównywanie treningów tego samego typu oraz o rozwinięcie analizy tętna na podstawie jak największej liczby badań; dostarczył też 41 losowych treningów do testów i szukania błędów. Claude przeczytał ok. 60 prac z PubMed (20 w pełnym tekście), wybrał z nich, co da się uczciwie policzyć z pliku, a co nie ([docs/tetno-przeglad-badan.md](docs/tetno-przeglad-badan.md)), i zaproponował resztę: części treningu, tętno na końcu interwału i spadek po 2 min, koszt tej samej pracy, VO2max ze schodów, podejścia na wędrówkach, ostrzeżenia o pomiarze i serię z pasmem zwykłych wahań. Na plikach autora (nie ma ich w repozytorium, tak jak danych z nich) znalazł i poprawił błędy odczytu i podziału; lista jest w [planie wersji](docs/docelowa-funkcjonalnosc.md). Sprawdzone testami z `test/domain/recording/`, `test/domain/trend_test.dart`, `test/data/fit_*_test.dart`, `test/ui/recording_*_test.dart` i `comparison_*_test.dart` oraz w uruchomionej aplikacji i w Chrome na prawdziwych plikach. Z 86 błędów wprowadzonych celowo testy wykryły 62; dla 23 Claude dopisał testy, a jeden pokazał zbędny kod, którego już nie ma. |
| kreator z komórek 0.4.0: `lib/domain/protocol_part.dart`, `protocol_step.dart`, `protocol_draft.dart`, `protocol_template.dart`, `length_cell.dart`, `segment_length.dart`, `ramp_up_draft.dart`, `intensity_targets.dart`, zmiany w `lib/domain/protocol_notation.dart`, `intensity.dart`, `ramp_up.dart` i `heart_rate_analysis.dart`, `lib/ui/protocol/`, `lib/ui/editor/` (`ramp_up_rows.dart`, `paste_*.dart`, `discard_guard.dart`, `form_errors.dart`), `lib/ui/widgets/` (`draggable_rows.dart`, `row_places.dart`, `choice_pill.dart`, `threshold_power_dialog.dart`), zapowiedź następnego odcinka w `lib/ui/widgets/protocol_player.dart` | Claude | Autor po testach 0.3.8 opisał, jak chce wpisywać serie rozgrzewkowe i treningi wytrzymałościowe: przyciski, które dodają wiersze z osobnymi komórkami, podział na rozgrzewkę, część główną i rozchodzenie, lista układów do wyboru, kolejność zmieniana przez przytrzymanie, następny odcinek widoczny w trakcie, „Ćwiczenie” na całą szerokość i jeden przykładowy plan; poprosił też o nowe struktury z badań. W ankiecie z 24 grudnia wybrał pasek tygodni, przerwę jako osobny element, trzy miary intensywności (% FTP, RPE, „na maksa”) i stały ciężar serii rozgrzewkowej. Claude wybrał z 24 prac układy i 15 protokołów ([docs/struktury-wytrzymalosci.md](docs/struktury-wytrzymalosci.md) mówi, co w nich zrobiono i czego z nich nie wynika) i dobrał resztę: podział protokołu na klasy, jedno odliczanie dla zmiennego tempa, poziomy intensywności od 1 do 5, waty z mocy progowej, te same komórki w analizie pliku i własne przestawianie wierszy, bo lista z Fluttera nie pozwalała przenieść wysokiej karty nad niską (błąd znalazł test). Stare plany, kody i kopie czyta tak jak dotąd. Sprawdzone testami z `test/domain/protocol_*_test.dart`, `ramp_up_draft_test.dart`, `heart_rate_analysis_test.dart`, `test/ui/protocol_editor_test.dart`, `draggable_rows_test.dart`, `row_places_test.dart`, `endurance_test.dart`, `editor_test.dart` i `recording_scheme_test.dart` oraz w Chrome w rozmiarze iPhone'a, w jasnym i ciemnym motywie: wpisanie i zapisanie treningu, przestawianie palcem z przewijaniem, odliczanie z przejściem do następnego odcinka. Z 77 błędów wprowadzonych celowo testy wykryły 56; dla 20 Claude dopisał testy, a jeden pokazał zbędny kod, którego już nie ma. |
| karty opcji 0.4.1: `lib/ui/widgets/option_card.dart`, `option_sheet.dart`, zmiany w `lib/ui/protocol/template_sheet.dart`, `lib/ui/editor/special_menu.dart`, `lib/ui/recording/scheme_sheet.dart`, `zone_choice.dart` i `lib/ui/tools_tab.dart` | Claude | Autor zauważył na telefonie, że w oknie „Element części głównej” układy zlewają się ze sobą, i jako wzór wskazał karty z zakładki Narzędzia. Potem poprosił o to samo w oknach „Specjalistyczne” i „Wybierz schemat” i zaznaczył na zrzucie, które odstępy w karcie zwęzić. Claude wydzielił wspólną kartę i wspólne okno, a sam dodał: taki sam wygląd wyboru stref, cienką krawędź okna w ciemnych motywach i odstęp ostatniej karty od paska systemu. Że każda opcja ma w każdym oknie i motywie własną kartę w innym kolorze niż tło, mieści się na wąskim ekranie i ma podane odstępy, sprawdza `test/ui/option_sheets_test.dart`; wykrył wszystkie 8 celowo wprowadzonych błędów. Wygląd obejrzany w Chrome w trzech rozmiarach ekranu, w jasnym i czarnym motywie. |
| piramida, suma powtórzeń, tabela % 1RM, przelicznik RIR i RPE, tętno i raport z serii 0.5.0: `lib/domain/set_pattern/`, `rep_total_exercise.dart`, `percent_table.dart`, `effort_scale.dart`, `recording/heart_rate_overlay.dart`, `recording/aligned_recordings.dart`, zmiany w `lib/domain/exercise.dart`, `lighter_week.dart`, `progression.dart`, `set_correction.dart`, `week_change.dart` i `workout_session.dart`, `lib/ui/editor/` (`pyramid_*.dart`, `special_goal.dart`, `week_stepper.dart`), `lib/ui/percent_table_screen.dart`, `effort_scale_screen.dart`, `lib/ui/recording/` (`report.dart`, `report_blocks.dart`, `series_report*.dart`, `heart_rate_overlay_chart.dart`, `series_trend_chart.dart`), `lib/ui/widgets/` (`pyramid_card.dart`, `pyramid_shape.dart`, `target_weight_field.dart`, `rep_total_bar.dart`, `effort_grid.dart`) | Claude | Pomysł na piramidę autor zapisał przy wersji 0.3.7, a z listy rzeczy na później wybrał te trzy. W ankiecie z 25 grudnia zdecydował, że serie w drodze do top setu zapisują się jak robocze, każda seria po nim może być inna, w sumie powtórzeń ciężar rośnie po zmieszczeniu się w limicie serii, a tabela % 1RM ma oba widoki do przełączania. Claude dobrał resztę: ciężar serii w drodze z planowanego top setu, a lżejszych z tego, który wyszedł, średni interwał jako drugi widok tętna, zastrzeżenie przy niepewnym wniosku w raporcie i przykłady na start. Badania i źródła opisują [docs/techniki-specjalistyczne.md](docs/techniki-specjalistyczne.md) i [docs/tabela-procentow.md](docs/tabela-procentow.md), razem z tym, czego nie udało się sprawdzić. Back-off przeniósł się do wspólnej klasy układów, a raport z treningu do wspólnej klasy raportów. Kod planu i plik bez nowych elementów są bajt w bajt takie jak w 0.4.1, a obie wersje czytają je nawzajem. Sprawdzone testami z `test/domain/pyramid_test.dart`, `rep_total_test.dart`, `percent_table_test.dart`, `effort_scale_test.dart`, `recording/heart_rate_overlay_test.dart`, `test/ui/set_patterns_test.dart`, `tools_test.dart`, `recording_series_test.dart` i `series_report_test.dart`, na siedmiu prawdziwych treningach autora (bez dodawania ich do repozytorium) i w Chrome na ekranach od 320 do 440 px, w jasnym i ciemnym motywie. Z 217 błędów wprowadzonych celowo 83 przeszły przez testy dobrane do pliku. Dla 38 Claude dopisał testy albo usunął zbędny warunek, 8 wykryły inne testy, a pozostałe nie zmieniają działania albo zmieniają sam wygląd, np. grubość linii. |
| `assets/plans/*.json` | Claude | Przepisanie treningów z PDF-ów autora. Serie, powtórzenia, tempo, RIR i przerwy porównane z oryginałem. |
| `test/` | Claude | Testy wygenerowane w całości. |
| `.github/workflows/`, `android/app/build.gradle.kts` | Claude | Konfiguracja wygenerowana w całości. Składnia sprawdzona programem actionlint; zadania `web` i `pages` z wersji 0.3.0 parserem YAML i przy wydaniu 0.3.0 na GitHubie. Ponowne uruchomienie publikacji (podmiana plików w istniejącym wydaniu) sprawdzone z atrapą polecenia `gh`. Podpis Androida sprawdzony próbnym kluczem utworzonym tymi samymi poleceniami co w README (`apksigner verify`); prawdziwy klucz utworzył autor u siebie. |
| `android/`, `ios/`, `windows/` | Claude | Szkielet z polecenia `flutter create`. Zmienione: nazwa aplikacji, rozmiar okna, ikona (narysowana skryptem) oraz dźwięk i wibracja w `MainActivity.kt`. |
| `README.md`, `docs/` | Claude | Tekst wygenerowany na podstawie wymagań autora i kodu. |
