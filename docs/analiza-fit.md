# Analiza pliku .fit: skąd dane, jak liczone i na ile pewne

Narzędzie „Analiza pliku .fit” otwiera dowolny plik z zegarka, bez planu
i bez zapisywania. Plik zostaje na urządzeniu, a po wyjściu z ekranu analiza
znika. Tętno liczy ta sama klasa co po treningu z aplikacji, więc jej opis
jest w [analiza-tetna.md](analiza-tetna.md). Badania, z których wynikają
wskaźniki tętna i wydolności, zebrałem w
[tetno-przeglad-badan.md](tetno-przeglad-badan.md). Tutaj jest reszta.

## Odczyt pliku

- Kanały: tętno, prędkość, moc, kadencja, kontakt z podłożem, oscylacja,
  długość kroku, oddechy, wysokość, dystans i położenie. Moc z czujników
  zapisujących pola producenta (np. Stryd) też jest czytana.
- Jedna wartość na sekundę. Przerwy do 15 s wypełnia prosta. Tętno zostaje
  przy tym liczbą całkowitą, a połówki przy wcześniejszym pomiarze:
  zaokrąglane zawsze w górę zawyżałyby średnią.
- Zegarek w trybie oszczędnym nie zapisuje nic, dopóki nic się nie zmienia,
  nawet przez kilkadziesiąt sekund. Gdy stoper wtedy działał, prosta wypełnia
  przerwy do minuty. Dłuższe i te z zatrzymanym stoperem zostają puste.
- Wartości, których człowiek nie osiągnie, odpadają. Plik z kilkoma
  dyscyplinami daje kilka treningów do wyboru, tak samo jak kilka plików naraz
  i archiwum ZIP, także z kolejnymi archiwami w środku.
- Strefy tętna są z zegarka, jeśli plik je ma. Gdy zegarek liczy je od progu
  mleczanowego, a nie od tętna maksymalnego, ekran o tym mówi.
- Przy pasie na klatce nowsze zegarki dopisują też tętno z nadgarstka
  (pole 136, nieopisane przez producenta). Służy tylko do sprawdzenia pasa.

Kadencja w biegu, marszu i na schodach to kroki obu nóg.

## Skąd program wie, gdzie są interwały

1. **Jeden sygnał wysiłku od 0 do 1.** Praca (moc, prędkość albo kroki)
   reaguje od razu, ale nie zawsze mówi o wysiłku, np. pod górę. Tętno mówi
   o nim zawsze, tylko z opóźnieniem. Dlatego z tętna liczy się poziom, do
   którego ono zmierza: średnia z 9 s plus tempo zmian razy 40, 60 albo 80 s.
   Sygnał to średnia z pracy i tego poziomu. W pauzach zegarka zostaje samo
   tętno.
2. **Podział na równe odcinki.** Program szuka podziału, w którym odchylenia
   od średnich odcinków są najmniejsze, a za każdy odcinek dolicza karę.
   To zadanie rozwiązuje dokładnie metoda PELT [1].
3. **Wybór mocnych odcinków.** Sprawdza każdy możliwy próg między poziomami.
   Wygrywa podział, w którym mocne odcinki są podobne do siebie, wyraźnie
   mocniejsze od przerw i zajmują sporą część treningu.
4. **Dokładne granice.** Każda przesuwa się najwyżej o 90 s w miejsce
   największego skoku. Przy samym tętnie początek to ostatnia chwila blisko
   najniższego, a koniec ostatnia blisko najwyższego.

Podział, który nie spełnia warunków, daje pustą listę: różnica między pracą
a przerwą co najmniej 0,25, rozrzut pracy najwyżej połowa tej różnicy,
odcinki średnio do 30 minut, przerwy do 15 minut i dość przerw. Wtedy program
szuka jednego najmocniejszego ciągłego wysiłku od 8 minut.

## Narzucony schemat

Zamiast zgadywać, można powiedzieć programowi, co było rozgrzewką, wysiłkiem,
przerwą i rozchodzeniem: wybrać gotowy schemat, własny, protokół z planu albo
wpisać inny. Skąd są gotowe, mówi
[przegląd badań](tetno-przeglad-badan.md#skąd-są-gotowe-schematy).

- Schemat przesuwa się po zapisie do miejsca, w którym wysiłek najbardziej
  różni się od przerw. Może wystawać poza zapis, bo zegarek rusza czasem
  w trakcie rozgrzewki, ale im mniej go zapis obejmuje, tym gorsza ocena
  (różnica razy kwadrat objętej części).
- Potem granice dociągają się do zmian na wykresie. Można to wyłączyć i wtedy
  odcinki trwają co do sekundy tyle, ile w schemacie. Skrajne lekkie odcinki
  zostają tak długie jak w schemacie, bo na wykresie nie widać, gdzie się
  zaczęły.
- Gdy różnica między wysiłkiem a przerwami jest mniejsza niż 0,5, ekran
  ostrzega, że schemat nie pasuje. Na prawdziwych treningach dobre schematy
  dawały 0,58–0,75, a złe najwyżej 0,48.

## Wskaźniki

| Wskaźnik | Jak liczony | Skąd |
|---|---|---|
| Na uderzenie serca | praca w odcinkach wysiłku podzielona przez średnie tętno: metry, dżule albo centymetry w górę | [2] |
| Zmiana, ciągły wysiłek | to samo w drugiej połowie do pierwszej, od 10. minuty i od 20 min wysiłku | [2], [3] |
| Zmiana, interwały | ostatni do drugiego; praca z całego interwału, tętno z jego drugiej połowy; od trzech podobnej długości | przyjęte |
| O ile tętno wyższe | tętno pod koniec minus tętno z początku razy stosunek pracy | przyjęte |
| Moc znormalizowana | średnia krocząca z 30 s, czwarta potęga, średnia, czwarty pierwiastek | [4] |
| Zmienność | moc znormalizowana do średniej | [4] |
| Tętno wysiłku | średnia z ostatnich 30 s interwałów, w ciągłym wysiłku z całego | [10] |
| Tętno przy tej samej pracy | 60 + (tętno wysiłku − 60) × praca odniesienia / praca; do 15% różnicy pracy | przyjęte, za [11] |
| Koniec rozgrzewki | średnie tętno z jej ostatniej minuty, od 3 min rozgrzewki | przyjęte, za [10] |
| Koszt tej samej pracy | tętno podzielone przez pracę z 10 min względem minut 10–20 wysiłku | za [3] |
| Szacowany VO2max | (metry w górę na minutę × 2) / zajęta część zakresu tętna + 3,5 | [11], [12] |
| Najlepsze odcinki | najwyższa średnia z 15 s do 2 h; pauza to zero pracy, a tętno liczy się z samego pomiaru, jeśli brakuje najwyżej 5% | – |
| Najszybsze odcinki | najkrótszy czas na 400 m, 1 km, 5 km itd., z ułamkiem ostatniej sekundy | – |
| Technika | średnio, w pierwszej i ostatniej ćwiartce albo w pierwszym i ostatnim interwale | [5] |
| W górę i w dół | zmiany wysokości od 2 m, bez postojów i pauz | [6] |
| Nachylenie | na odcinku 100 m | przyjęte |
| Tempo po płaskim | prędkość razy koszt energii przy danym nachyleniu, podzielony przez koszt na płaskim | [7] |

Koszt energii biegu na metr przy nachyleniu *i*, w J/kg, to wielomian
z pracy Minettiego [7], podany też w [9]:
155,4*i*⁵ − 30,4*i*⁴ − 43,3*i*³ + 46,3*i*² + 19,5*i* + 3,6. Przy +45%, 0, −20%
i −45% daje wartości w granicach odchylenia, które podaje streszczenie [7].
W tym wzorze nachylenie jest obcięte do ±45%, bo dalej autorzy nie
mierzyli. Najbardziej stromy odcinek trasy jest pokazany bez obcinania.

## Długi wysiłek

„Koszt tej samej pracy” pokazuje się w ciągłym wysiłku od 40 minut. Punkt
odniesienia to 10 minut po 10 minutach rozgrzania. Każdy następny punkt to
średnia z 10 minut, a liczą się tylko te, w których praca różniła się od
początku najwyżej o 15%. Początkiem zmęczenia jest chwila, od której koszt
wynosi co najmniej +5% i nie wraca już poniżej +3%. Próg 5% jest przyjęty; to
ten sam, którego trenerzy używają przy porównaniu połówek [2].

Dryf tętna z ciągłego wysiłku liczy się tylko wtedy, gdy średnie z kolejnych
minut leżą równo, najwyżej ok. 5 uderzeń od prostej. W sprawdzonych treningach
równe wysiłki miały 0,3–3,9, a wędrówki, basen i miasto 6–22.

## Wędrówki i trasa w terenie

Od 100 m przewyższenia trasa dzieli się na podejścia i zejścia (nachylenie od
5%), odcinki płaskie i postoje. Każda część ma czas, tętno, metry i metry na
godzinę ruchu.

- **Postój** to pauza zegarka albo ruch wolniejszy niż 0,2 m/s, chyba że
  wysokość rośnie szybciej niż 180 m na godzinę: na stromym szlaku prawie nie
  widać ruchu do przodu. Szybciej niż 0,5 m/s w górę w miejscu jedzie się
  windą.
- **Podejście** ma co najmniej 40 m i 4 min ruchu. Nie przerywa go postój,
  wypłaszczenie do 5 min ani zejście do 15 m.
- **Podobne podejścia** to pierwsze i ostatnie od 100 m, których nachylenie
  różni się najwyżej o jedną trzecią. Porównanie mówi, ile metrów w górę
  przypadło na uderzenie serca na początku i na końcu dnia.

Wydajności z prędkości na wędrówce i na nartach nie ma, bo tam decyduje teren.

## Szacowany VO2max

Tylko na schodach, bo z biegu i z roweru liczy go sam zegarek. Metr w górę
kosztuje ok. 2 ml tlenu na kilogram [12], a procent zakresu tętna odpowiada
procentowi zakresu zużycia tlenu [11].

- Liczą się wysiłki od 3 minut, w których tętno doszło do 80% maksymalnego:
  kroki z całego odcinka i tętno z ostatniej minuty, a w dłuższych
  z 10. minuty, bo później rośnie ono samo.
- Spoczynkowego plik nie podaje, więc przyjęte jest 60. Przy tętnie od 85%
  maksymalnego 10 uderzeń różnicy zmienia wynik o ok. 2%.
- Przedział ±20% bierze się z błędu podobnych testów i szacunków z zegarków
  ([przegląd](tetno-przeglad-badan.md#wydolność)).

Na prawdziwych treningach interwały 4-minutowe dawały wynik w granicach 5% od
tego, który zegarek podawał z innych dyscyplin, a odcinki 10–20 min o 8–15%
niższy. Dlatego porównywać można tylko takie same treningi.

## Seria treningów

Kilka plików wybranych naraz tworzy serię. Wszystkie treningi dzieli ten sam
schemat albo to samo szukanie interwałów i wszystkie mają te same strefy.

- **Poza serią** zostają treningi bez daty, z innej dyscypliny, z inną liczbą
  albo długością interwałów, z niepasującym schematem i z pracą różną
  o połowę. Ekran mówi, które i dlaczego.
- **Kierunek zmian** to prosta dopasowana metodą najmniejszych kwadratów do
  wszystkich treningów, z prawdziwymi odstępami w czasie. Potrzeba co
  najmniej trzech.
- **Zmiana jest wyraźna**, gdy przekracza dwa błędy standardowe, czyli
  z samych wahań wyszłaby rzadziej niż raz na 20 serii. Wahania to rozrzut
  wokół prostej, ale nie mniej niż zwykły błąd pomiaru, bo z trzech treningów
  rozrzut wychodzi czasem za mały.

| Wskaźnik | Przyjęty błąd jednego pomiaru | Skąd |
|---|---|---|
| Tętno | 3 uderzenia | [10] |
| Szacowany VO2max | 2%, czyli te same 3 uderzenia | [10] |
| Praca | 1% | przyjęte |
| Spadek po 60 s i 2 min | 25%, podzielone przez pierwiastek z liczby interwałów | 25% z [10], reszta przyjęta |
| Czas od 90% | 1 min | przyjęte |
| Zmiana w trakcie | 2 punkty procentowe | przyjęte |
| TRIMP | 5% | przyjęte |

Gdy rosła też praca, a tętno doszło do 95% maksymalnego, wniosek
dopisuje zastrzeżenie: serce nie nadąża wtedy za pracą, więc przeliczone tętno
maleje także od samego mocniejszego wysiłku.

### Tętno całej serii na jednej osi

Wykres ma dwa widoki. Im późniejszy trening, tym mocniejszy odcień linii.

- **Cały trening**: pierwsze interwały zaczynają się w tym samym miejscu,
  a trening z krótszą rozgrzewką dostaje z przodu pusty czas. Bez interwałów
  wszystkie treningi zaczynają się od startu.
- **Średni interwał**: z każdego treningu jedna linia, średnia ze wszystkich
  jego interwałów i przerw po nich, sekunda po sekundzie.
  - Wysiłek liczy się od początku interwału, a przerwa od jego końca. Gdy
    interwały różnią się o kilka sekund, spadek tętna się nie rozmywa.
  - Wysiłek trwa na wykresie tyle, ile najkrótszy interwał z całej serii.
  - Ostatni interwał liczy się tylko wtedy, gdy zapis trwał po nim tak długo
    jak najkrótsza przerwa.
  - Widoku nie ma, gdy w którymś treningu najdłuższy interwał jest o ponad
    połowę dłuższy od najkrótszego, np. w piramidzie 1-2-3-2-1 min.

Liczba przy dacie to tętno pod koniec interwałów, to samo co w tabeli
treningów, a po wskazaniu chwili na wykresie tętno z tej chwili.

### Raport z serii

Raport ma te same liczby co ekran, jako obraz albo wiadomość. Wniosek pochodzi
z wskaźnika wybranego na ekranie. Objaśnienia dla trenera zostają na ekranie,
ale zastrzeżenie, że zmiana mogła wyjść z samych wahań albo z mocniejszego
wysiłku, jest zawsze razem z wnioskiem.

## Niepewny pomiar tętna

Program mówi o tym sam, zanim ktoś wyciągnie wnioski:

- **Pas i nadgarstek się nie zgadzają**: średnie z 30 s różnią się o ponad
  10 uderzeń przez co najmniej 5% czasu i minutę. Przy sprawnym pasie było to
  najwyżej 1,6% czasu. Można wtedy wziąć tętno z nadgarstka.
- **Rytm kroków zamiast tętna**: przez co najmniej 2 min tętno równa się
  krokom co do 3, a na początku albo na końcu przeskakuje o 15 w 10 s.
- **Nagła zmiana poziomu**: w 5 s co najmniej o 25 uderzeń, a poziom z pół
  minuty przed i po różni się o co najmniej 20. W treningach z pasem
  największa zmiana w 5 s to 18, a przy samym nadgarstku taki skok miało 20
  z 36 zapisów, prawie zawsze w górę: czujnik przez kilka minut zaniżał
  tętno i nagle je złapał. Pierwsze 2 min się nie liczą.
- **Brakuje pomiaru** przez co najmniej 5% czasu bez pauz.
- **Tętno ponad maksymalnym** ze stref (średnia z 5 s).

## Poprawki zapisu

- **Podwójne kroki na schodach.** Zegarek liczy kroki po wstrząsach i na
  schodach czasem bierze jeden za dwa. Odczyt jest dzielony na pół w dwóch
  przypadkach:
  - w ciągu 2 min tempo co najmniej 5 razy przeskakuje na dwa razy niższe;
    same niższe odczyty nie wystarczą, bo taka bywa przerwa między
    interwałami,
  - przy 85 krokach na minutę i więcej tętno jest tak niskie, że wynikałby
    z tego VO2max od 60 ml/kg/min (liczony jak wyżej). Podwójne kroki dają
    zwykle 70–100, więc w sprawdzonych treningach próg rozdzielił je od
    prawdziwych bez pomyłki.

  Wzór ACSM dla stopni [8] liczy też schodzenie, więc tu się nie nadaje. Całą
  poprawkę da się cofnąć, a ktoś z VO2max ponad 60 powinien to sprawdzić.
- **Skoki tętna.** Skok to różnica ponad 15 uderzeń od wartości środkowej
  z 31 s, która pojawiła się w 2 s. Zastępuje go prosta, ale dopiero, gdy
  użytkownik o to poprosi.
- **Przycięcie** zostawia zaznaczony fragment i liczy wszystko od nowa.

Oryginał zostaje nietknięty, więc każdą poprawkę da się cofnąć.

## Porównanie dwóch plików

- Starszy trening jest zawsze pierwszy, a różnica to nowszy minus starszy.
- Wykresy nakładają się tak samo jak w serii: od pierwszego interwału albo od
  startu.
- Strefy i sposób podziału są te same dla obu.
- Wniosek na górze porównuje tętno przy tej samej pracy, liczone tak jak
  w serii. Różnicę poniżej 3% nazywa zwykłymi wahaniami z dnia na dzień
  ([analiza-tetna.md](analiza-tetna.md)). Gdy praca różniła się o ponad 15%,
  nie ocenia wcale.
- Części treningu (rozgrzewka, wysiłek, przerwy, rozchodzenie) mają własną
  tabelę.
- Bieg i rower porównuje się tylko po tętnie.

## Sprawdzenie na prawdziwych plikach

Pliki nie są w repozytorium, a testy budują własne.

| Co | Wynik |
|---|---|
| Odczyt | na plikach testowych biblioteki python-fitparse liczba pomiarów, średnia, najniższa i najwyższa wartość każdego kanału takie same |
| Moc znormalizowana | taka sama jak w liczniku: 301 i 228 W |
| Najlepsze odcinki | takie same jak w osobnym rachunku w Pythonie, od 15 s do 1 h i od 1 do 40 km |
| Przewyższenie | średnio 9% różnicy od sumy podanej przez zegarki (połowa porównań do 7%); na wędrówkach autora 3,4% |
| Interwały | z 12 treningów na schodach znalezione we wszystkich 10 interwałowych i w żadnym z dwóch ciągłych; w zwykłych biegach i jazdach rzadko |
| Granice z samego tętna | w większości do 15 s od tych z kroków |
| Uzupełnianie ciszy | w plikach z wioślarza brakowało 11–34% tętna, teraz do 2%, więc TRIMP z nich był wcześniej za niski |
| Nakładanie serii | siedem treningów 4 × 4 min na schodach: pierwsze interwały w tym samym miejscu, a średni interwał pokazuje różnice, których nie widać na całym treningu |
| 41 losowych treningów autora | wędrówki, schody, bieżnia, wioślarz, basen, rower i narty; wszystkie się otwierają, a znalezione na nich błędy opisuje wersja 0.3.8 w [planie wersji](docelowa-funkcjonalnosc.md) |

## Czego nie traktować jako pewnik

- **Skala 5 i 10%** przy zmianie wydajności pochodzi z praktyki trenerskiej
  [2], a nie z badań. W maratonie zmiana wiąże się z wynikiem [3], ale
  liczono ją tam inaczej. Dla interwałów nie znalazłem żadnej skali.
- **Na uderzenie serca** rośnie samo przy większym wysiłku, więc porównywać
  można tylko podobne treningi.
- **Technika** zależy od tempa [5]. Dłuższy kontakt z podłożem pod koniec
  może znaczyć tyle, że bieg był wolniejszy.
- **Tempo po płaskim** nie widzi podłoża, wiatru ani zmęczenia. Koszt
  zmierzono u dziesięciu biegaczy, którzy zbiegali o ok. 40% oszczędniej niż
  osoby niećwiczące w innych pracach [7], więc na zbiegach amator dostanie
  tempo za wolne.
- **Kroki na schodach.** Bardzo wolnych kroków zegarek nie widzi wcale, więc
  rozgrzewka może mieć dziury.
- **Moc znormalizowana** ma sens od ok. 20 minut, a poniżej 10 minut pomija
  za dużo początku [4], więc z tak krótkich zapisów aplikacja jej nie podaje.

## Źródła

Prace [1], [5], [7], [8] i [11] znam ze streszczeń (PubMed i strona uczelni),
z [9] sam fragment ze wzorem, a [3], [10], [12] oraz strony [2], [4] i [6]
czytałem w całości.

1. Killick R, Fearnhead P, Eckley IA. Optimal detection of changepoints with
   a linear computational cost. J Am Stat Assoc 2012.
   <https://doi.org/10.1080/01621459.2012.737745>
2. TrainingPeaks: Aerobic Endurance and Decoupling oraz Aerobic Decoupling and
   Efficiency Factor.
   <https://www.trainingpeaks.com/coach-blog/aerobic-endurance-and-decoupling/>,
   <https://help.trainingpeaks.com/hc/en-us/articles/204071724-Aerobic-Decoupling-and-Efficiency-Factor>
3. Smyth B i in. Decoupling of internal and external workload during
   a marathon: an analysis of durability in 82,303 recreational runners.
   Sports Med 2022. <https://doi.org/10.1007/s40279-022-01680-5>
4. TrainingPeaks: Understanding Normalized Power Calculations to Coach
   Cyclists, Normalized Power oraz Why is my normalized power lower than my
   average power?
   <https://www.trainingpeaks.com/coach-blog/normalized-power-how-coaches-use/>,
   <https://help.trainingpeaks.com/hc/en-us/articles/204071804-Normalized-Power>,
   <https://help.trainingpeaks.com/hc/en-us/articles/218243287-Why-is-my-normalized-power-lower-than-my-average-power>
5. van Oeveren BT i in. The biomechanics of running and running styles:
   a synthesis. Sports Biomech 2024.
   <https://doi.org/10.1080/14763141.2021.1873411>
6. Strava: Elevation.
   <https://support.strava.com/hc/en-us/articles/115001294564-Elevation>
7. Minetti AE i in. Energy cost of walking and running at extreme uphill and
   downhill slopes. J Appl Physiol 2002.
   <https://doi.org/10.1152/japplphysiol.01177.2001>
8. Latin RW i in. The accuracy of the ACSM stair-stepping equation. Med Sci
   Sports Exerc 2001. <https://doi.org/10.1097/00005768-200110000-00026>
9. Minetti AE, Pavei G. Update and extension of the ‘equivalent slope’ of
   speed-changing level locomotion in humans. J Exp Biol 2018.
   <https://doi.org/10.1242/jeb.182303>
10. Buchheit M. Monitoring training status with HR measures: do all roads lead
    to Rome? Front Physiol 2014. <https://doi.org/10.3389/fphys.2014.00073>
11. Swain DP, Leutholtz BC. Heart rate reserve is equivalent to %VO2 reserve,
    not to %VO2max. Med Sci Sports Exerc 1997.
    <https://doi.org/10.1097/00005768-199703000-00018>
12. von Schaumburg L i in. Submaximal testing to estimate aerobic capacity
    using a Matrix C5x stepmill. J Hum Kinet 2022. Wzór jest z pracy Hollanda
    z 1990 r. <https://doi.org/10.2478/hukin-2022-0055>
