# Analiza pliku .fit: skąd dane, jak liczone i na ile pewne

Narzędzie „Analiza pliku .fit” otwiera dowolny plik z zegarka, bez planu
i bez zapisywania. Plik zostaje na urządzeniu, a po wyjściu z ekranu analiza
znika. Tętno liczy ta sama klasa co po treningu z aplikacji, więc jej opis
jest w [analiza-tetna.md](analiza-tetna.md). Tutaj jest reszta.

## Odczyt pliku

- Kanały: tętno, prędkość, moc, kadencja, kontakt z podłożem, oscylacja,
  długość kroku, oddechy, wysokość, dystans i położenie. Moc z czujników
  zapisujących pola producenta (np. Stryd) też jest czytana.
- Jedna wartość na sekundę. Przerwy do 15 s wypełnia prosta, dłuższe są
  pauzą i zostają puste.
- Wartości, których człowiek nie osiągnie, odpadają. Plik z kilkoma
  dyscyplinami daje kilka treningów do wyboru.
- Strefy tętna są z zegarka, jeśli plik je ma.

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
odcinki średnio do 30 minut i dość przerw. Wtedy program szuka jednego
najmocniejszego ciągłego wysiłku od 8 minut.

**Wpisany protokół** przesuwa się po zapisie do miejsca, w którym praca
najbardziej różni się od przerw, a potem jego granice dociągają się do
wykresu. Skrajne lekkie odcinki, zwykle rozgrzewka i rozchodzenie, zostają tak
długie jak w protokole, bo na wykresie nie widać, gdzie się zaczęły. Gdy
różnica jest mała, ekran ostrzega, że protokół słabo pasuje.

## Wskaźniki

| Wskaźnik | Jak liczony | Skąd |
|---|---|---|
| Na uderzenie serca | praca w odcinkach wysiłku podzielona przez średnie tętno: metry, dżule albo centymetry w górę | [2] |
| Zmiana, ciągły wysiłek | to samo w drugiej połowie do pierwszej, od 10. minuty i od 20 min wysiłku | [2], [3] |
| Zmiana, interwały | ostatni do drugiego; praca z całego interwału, tętno z jego drugiej połowy; od trzech podobnej długości | przyjęte |
| O ile tętno wyższe | tętno pod koniec minus tętno z początku razy stosunek pracy | przyjęte |
| Moc znormalizowana | średnia krocząca z 30 s, czwarta potęga, średnia, czwarty pierwiastek | [4] |
| Zmienność | moc znormalizowana do średniej | [4] |
| Najlepsze odcinki | najwyższa średnia z 15 s do 2 h, pauza liczy się jako zero | – |
| Najszybsze odcinki | najkrótszy czas na 400 m, 1 km, 5 km itd., z ułamkiem ostatniej sekundy | – |
| Technika | średnio, w pierwszej i ostatniej ćwiartce albo w pierwszym i ostatnim interwale | [5] |
| W górę i w dół | zmiany wysokości od 2 m, bez postojów i pauz | [6] |
| Nachylenie | na odcinku 100 m | przyjęte |
| Tempo po płaskim | prędkość razy koszt energii przy danym nachyleniu, podzielony przez koszt na płaskim | [7] |

Koszt energii biegu na metr przy nachyleniu *i*, w J/kg, to wielomian
z pracy Minettiego [7], podany też w [9]:
155,4*i*⁵ − 30,4*i*⁴ − 43,3*i*³ + 46,3*i*² + 19,5*i* + 3,6. Przy +45%, 0, −20%
i −45% daje wartości w granicach odchylenia, które podaje streszczenie [7].
Nachylenie jest obcięte do ±45%, bo dalej autorzy nie mierzyli.

## Poprawki zapisu

- **Podwójne kroki na schodach.** Zegarek liczy kroki po wstrząsach i na
  schodach czasem bierze jeden za dwa. Odczyt jest dzielony na pół, gdy obok
  jest dużo odczytów dwa razy mniejszych albo gdy tempo od 85 kroków na
  minutę trwa przy tętnie poniżej 78% maksymalnego. Według równania ACSM
  dla stopni [8] 85 kroków po 20 cm to ok. 50 ml tlenu na kilogram na minutę,
  a tak ciężkiej pracy nie da się robić przy niskim tętnie. Równanie
  sprawdzano przy 20 i 25 krokach na minutę, więc to tylko szacunek i całą
  poprawkę da się cofnąć.
- **Skoki tętna.** Skok to różnica ponad 15 uderzeń od wartości środkowej
  z 31 s, która pojawiła się w 2 s. Zastępuje go prosta, ale dopiero, gdy
  użytkownik o to poprosi.
- **Przycięcie** zostawia zaznaczony fragment i liczy wszystko od nowa.

Oryginał zostaje nietknięty, więc każdą poprawkę da się cofnąć.

## Porównanie dwóch plików

- Starszy trening jest zawsze pierwszy, a różnica to nowszy minus starszy.
- Strefy i sposób podziału są te same dla obu.
- Wniosek na górze mówi o tętnie dopiero, gdy różnica na uderzenie serca
  przekracza 3%, bo tyle wynoszą zwykłe wahania z dnia na dzień
  ([analiza-tetna.md](analiza-tetna.md)). Gdy sama praca różniła się o ponad
  3%, ekran to dopisuje, bo przy większym wysiłku ta liczba rośnie sama.
- Bieg i rower porównuje się tylko po tętnie.

## Sprawdzenie na prawdziwych plikach

Pliki nie są w repozytorium, a testy budują własne.

| Co | Wynik |
|---|---|
| Odczyt | na plikach testowych biblioteki python-fitparse liczba pomiarów, średnia, najniższa i najwyższa wartość każdego kanału takie same |
| Moc znormalizowana | taka sama jak w liczniku: 301 i 228 W |
| Najlepsze odcinki | takie same jak w osobnym rachunku w Pythonie, od 15 s do 1 h i od 1 do 40 km |
| Przewyższenie | średnio 9% różnicy od sumy podanej przez zegarki (połowa porównań do 7%); najgorzej tam, gdzie barometr pływał na postoju |
| Interwały | z 12 treningów na schodach znalezione we wszystkich 10 interwałowych i w żadnym z dwóch ciągłych; w zwykłych biegach i jazdach rzadko, np. przy długim postoju w środku |
| Granice z samego tętna | w większości do 15 s od tych z kroków |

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

Prace [1], [3], [5], [7] i [8] znam ze streszczeń (PubMed i strona uczelni),
z [9] sam fragment ze wzorem, a strony [2], [4] i [6] czytałem bezpośrednio.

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
