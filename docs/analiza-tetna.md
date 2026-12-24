# Analiza tętna: skąd dane, jak liczone i na ile pewne

Podopieczny dołącza do treningu wytrzymałościowego oryginalny plik `.fit`
z zegarka. Aplikacja zna godziny każdego odcinka protokołu, więc sama dzieli
zapis na interwały i przerwy.

Gdy trening zrobiono samym zegarkiem, godzin odcinków nie ma. Wtedy plan
szuka swojego miejsca na wykresie: tam, gdzie praca najbardziej różni się od
przerw. Zegarek mógł ruszyć w trakcie rozgrzewki albo stanąć przed
rozchodzeniem, więc plan może wystawać poza zapis z obu stron, a urwany
odcinek liczy się tyle, ile trwał. Miejsce można poprawić ręcznie. Skrajny
lekki odcinek zostaje tak długi jak w planie, bo na wykresie nie widać, gdzie
się zaczął.

## Co aplikacja bierze z pliku

- Tylko czas i tętno. Położenie, prędkość i resztę pomija i nigdzie nie
  zapisuje. Przy treningu zrobionym samym zegarkiem prędkość, moc i kroki
  pomagają znaleźć miejsce planu na wykresie, ale też się nie zapisują.
- Z całego zapisu zostaje czas protokołu, minuta przed nim i do 3 minut po
  nim.
- Jedna wartość na sekundę. Przerwy między pomiarami do 15 s wypełnia prosta,
  a dłuższe zostają puste. Gdy brakuje ponad 5% treningu, analiza o tym mówi.
- Tętno idzie do trenera w cotygodniowym kodzie: zwykle 750–1200 znaków na
  50 minut (zmierzone na 12 prawdziwych zapisach). Podopieczny może to
  wyłączyć.

## Wskaźniki

| Wskaźnik | Jak liczony | Skąd |
|---|---|---|
| Średnie i maksymalne w interwale | od początku do końca odcinka wysiłku | – |
| Spadek po 60 s | średnia z ostatnich 5 s interwału minus średnia z 5 s wokół 60. sekundy przerwy; gdy większość przerw jest krótsza niż minuta, po 30 s; przy przerwach krótszych niż 30 s wcale | [1], [2] |
| Spadek po 2 min | tak samo, gdy co najmniej połowa przerw trwa 2 min | [9] |
| Koniec interwału | średnia z ostatnich 30 s (w odcinkach krótszych niż minuta z drugiej połowy) | okno 30 s z [1] |
| Dojście do 90% | po ilu sekundach interwału tętno osiąga 90% maksymalnego | – |
| Najniższe w przerwie | najniższa wartość do początku następnego interwału | – |
| Dryf, ciągły wysiłek | druga połowa do pierwszej, licząc od 10. minuty; od 20 min równego wysiłku | [3], [4] |
| Dryf, interwały | ostatnie 30 s ostatniego interwału do ostatnich 30 s drugiego (w odcinkach krótszych niż minuta druga połowa); od trzech takich samych | przyjęte, okno 30 s z [1] |
| Powyżej 90% | czas z tętnem od 90% maksymalnego, w całości i w samych interwałach | [5] |
| TRIMP | minuty w strefach co 10% tętna maksymalnego: Z1 × 1, Z2 × 2, …, Z5 × 5 | Edwards, za [6] |
| RPE × minuty | RPE całego treningu razy jego czas | [6] |
| Na jedno uderzenie serca | droga, praca (J) albo przewyższenie na minutę wysiłku podzielone przez średnie tętno wysiłku | za [4] |
| W zaplanowanej strefie | jaka część wysiłku zaplanowanego w Z1–Z5 była w tej strefie | – |

Pauza w trakcie interwału przesuwa jego koniec, więc po takim odcinku spadku
się nie liczy. Interwał skończony wyraźnie przed czasem nie wchodzi do dryfu.

## Na ile można im wierzyć

- **Różnice między treningami.** Przegląd Buchheita [1] podaje typowy błąd ok.
  3% dla tętna w wysiłku i ok. 25% dla spadku po 60 s. Mniejsze różnice
  między dwoma treningami nic jeszcze nie znaczą. Aplikacja pisze to pod
  porównaniem.
- **Spadek tętna** wiąże się z wytrenowaniem, ale zależy też od
  intensywności, długości wysiłku i temperatury [2]. Porównywać można tylko
  ten sam protokół, więc aplikacja domyślnie wybiera ostatni trening z takimi
  samymi odcinkami.
- **Dryf** zaczyna się po 10–20 minutach wysiłku [3], stąd dolna granica
  20 minut. Skala „do 5% mało, ponad 10% dużo” pochodzi z praktyki
  trenerskiej [4], a nie z badań, i dotyczy ciągłego wysiłku. Dla interwałów
  nie znalazłem żadnej skali, więc aplikacja podaje samą liczbę.
- **Czas powyżej 90% tętna maksymalnego** to nie to samo co czas powyżej 90%
  VO₂max, o którym mówią zalecenia do interwałów [5]. Tętno dogania wysiłek
  z opóźnieniem, więc w krótkich odcinkach pokazuje za mało.
- **TRIMP Edwardsa** ma umowne współczynniki. Zgadza się z innymi miarami
  obciążenia, ale nie sprawdzono go z miarą fizjologiczną [6]. Liczy się
  zawsze ze stref co 10% tętna maksymalnego, nawet gdy na ekranie są inne. Do
  wersji 0.3.7 brał granice z zegarka i po przestawieniu go na próg mleczanowy
  ten sam trening dostawał o jedną piątą mniej.
- **Pomiar na nadgarstku** bywa zawodny. W jednym badaniu opaska Garmin
  vívosmart HR+ zaniżała tętno średnio o 14% w interwałach na rowerze, a na
  bieżni o 0,5% [7]. W innym pas na klatce był najbliżej EKG, a czujniki
  optyczne najgorzej wypadły na orbitreku z ruchomymi ramionami [8]. Do
  interwałów lepszy jest pas.

## Sprawdzenie odczytu pliku

Odczyt porównałem z biblioteką python-fitparse na 41 prawdziwych plikach
z zegarków i liczników (jej zestaw testowy, licencja MIT): 35 plików dało te
same wartości sekunda po sekundzie. Pozostałych sześciu biblioteka nie czyta
albo zgłasza w nich błąd; aplikacja z dwóch uszkodzonych odzyskuje tętno. Te
pliki nie są w repozytorium, a testy budują własne.

## Źródła

Prace [1] i [6] sprawdziłem w pełnym tekście, pozostałe w streszczeniach
z PubMed, a [4] na stronie wydawcy. Szerszy przegląd z wersji 0.3.8 jest
w [tetno-przeglad-badan.md](tetno-przeglad-badan.md).

1. Buchheit M. Monitoring training status with HR measures: do all roads lead
   to Rome? Front Physiol 2014. <https://doi.org/10.3389/fphys.2014.00073>
2. Daanen HAM i in. A systematic review on heart-rate recovery to monitor
   changes in training status in athletes. Int J Sports Physiol Perform 2012.
   <https://doi.org/10.1123/ijspp.7.3.251>
3. Coyle EF, González-Alonso J. Cardiovascular drift during prolonged
   exercise: new perspectives. Exerc Sport Sci Rev 2001.
   <https://doi.org/10.1097/00003677-200104000-00009>
4. TrainingPeaks: Aerobic endurance and decoupling oraz Efficiency factor and
   decoupling.
   <https://www.trainingpeaks.com/blog/aerobic-endurance-and-decoupling/>,
   <https://trainingpeaks.com/blog/efficiency-factor-and-decoupling>
5. Buchheit M, Laursen PB. High-intensity interval training, solutions to the
   programming puzzle. Part I. Sports Med 2013.
   <https://doi.org/10.1007/s40279-013-0029-x>
6. Haddad M i in. Session-RPE method for training load monitoring. Front
   Neurosci 2017. <https://doi.org/10.3389/fnins.2017.00612>
7. Reddy RK i in. Accuracy of wrist-worn activity monitors during common daily
   physical activities and types of structured exercise. JMIR Mhealth Uhealth
   2018. <https://doi.org/10.2196/10338>
8. Gillinov S i in. Variable accuracy of wearable heart rate monitors during
   aerobic exercise. Med Sci Sports Exerc 2017.
   <https://doi.org/10.1249/MSS.0000000000001284>
9. Mongin D i in. Heart rate recovery to assess fitness: comparison of
   different calculation methods in a large cross-sectional study. Res Sports
   Med 2023. <https://doi.org/10.1080/15438627.2021.1954513>
