# Tętno z zegarka: co mówią badania i co z tego jest w aplikacji

Przegląd do wersji 0.3.8. Pytanie brzmiało: co z pliku `.fit` da się
powiedzieć o przebiegu treningu i o wydolności tej osoby, a czego nie.
Przeczytałem ok. 60 prac z PubMed, z czego 20 w pełnym tekście. Na liście
źródeł są te, na których coś stoi; (S) oznacza samo streszczenie.

Wzory i progi, które wynikły z tego przeglądu, opisuje
[analiza-fit.md](analiza-fit.md).

## Wydolność

**Tętno przy tej samej pracy to najlepszy sygnał z pojedynczego pliku.**

- W metaanalizie krótkich testów z gier zespołowych niższe tętno przy tym
  samym wysiłku szło w parze z lepszą wytrzymałością (r = −0,58), a typowy
  błąd wynosił 1,6 punktu procentowego tętna maksymalnego [1]. Z dnia na dzień
  tętno waha się najmniej, ok. 3 uderzeń, przy 85–90% maksymalnego i przy
  bardzo mocnym wysiłku; przy lżejszym więcej [2].
- Da się to śledzić bez testów. Wskaźnik z tętna i tempa każdego zwykłego
  biegu przez 28 tygodni zmieniał się razem ze szczytową prędkością
  (r = 0,43–0,61) i z VO₂max (r = 0,49) [3].
- To samo robi jednak przeciążenie: tętno przy tej samej pracy jest niższe,
  a po wysiłku spada szybciej, tyle że praca wydaje się cięższa [4], [5].

*W aplikacji:* „Tętno przy tej samej pracy” w serii treningów i przy
porównaniu dwóch, tętno z końca rozgrzewki, zmiana dopiero ponad zwykłe
wahania i zastrzeżenie o zmęczeniu.

**Spadek tętna po wysiłku mówi coś dopiero od minuty.**

- W dużym badaniu z wydolnością wiązał się zwykły spadek po co najmniej
  minucie, najmocniej po 2 min u kobiet i 3 min u mężczyzn. Stała czasowa
  z dopasowanej krzywej nie wiązała się wcale [6].
- U wytrenowanych kolarzy po 4 tygodniach interwałów spadek był większy
  o ok. 7 uderzeń i zmieniał się razem z mocą i czasem na 40 km [7].
- Pojedynczy pomiar po 60 s ma błąd ok. 25% [8].

*W aplikacji:* spadek po 60 s i po 2 min, ze średnią z przerw; bez
dopasowywania krzywych.

**VO₂max z zegarka to przybliżenie.**

- Szacunki z wysiłku są średnio trafne, ale u jednej osoby różnią się od
  badania nawet o 10 ml/kg/min [9].
- Podstawą jest to, że procent zakresu tętna odpowiada procentowi zakresu
  zużycia tlenu [10]. Test na rowerze oparty na tej zasadzie miał błąd
  standardowy 3,4–4,0 ml/kg/min [11].
- Koszt schodów ruchomych podaje wzór Hollanda: zużycie tlenu to 3,5 plus 2 ml
  na kilogram i metr w górę [12]. Policzyłem go dla dwóch prac, w których tlen
  mierzono: przy 14 m/min daje 31,5 zamiast 33,5 ml/kg/min [13], a na ruchomych
  schodach przy 70 stopniach na minutę (przyjąłem 20 cm) 31,5 zamiast 30,1
  [14].

*W aplikacji:* szacowany VO2max tylko ze schodów, bo z biegu i roweru liczy go
sam zegarek. Zawsze z przedziałem ±20%.

## Przebieg treningu

**Interwały.**

- 4 × 8 min przy 90% tętna szczytowego poprawiło VO₂max bardziej niż 4 × 4 min
  przy 94% i 4 × 16 min przy 88% [15]. U chorych na serce najwięcej zyskali
  ci, którzy trzymali ponad 92% maksymalnego [16]. Liczy się więc i czas,
  i wysokość tętna.
- Czas powyżej 90% tętna maksymalnego to nie czas powyżej 90% VO₂max.
  W odcinkach po 30 s ten pierwszy był dłuższy niż w odcinkach po 3 min,
  a drugi krótszy [17].
- Przy stałej mocy tętno rośnie z interwału na interwał. Kto pilnuje samego
  tętna, musi zwalniać: w jednym badaniu o 30 W [18].

*W aplikacji:* czas od 90%, po ilu minutach interwału tętno tam dochodzi,
tętno z końca każdego interwału i spadek wydajności od drugiego do ostatniego.

**Długi wysiłek: liczy się, kiedy ta sama praca zaczyna kosztować więcej.**

- U 82 tys. maratończyków tętno rozchodziło się z tempem średnio od 25. km.
  Ci, u których stało się to później i słabiej, biegli szybciej [19].
- Dziesięć tygodni mocnych interwałów przesunęło początek takich zmian ze
  108 na 137 min i zmniejszyło je z 8,8 do 5,4% [20]. Przeglądy opisują to
  jako osobną cechę, „trwałość” (durability) [21], [22].
- W upale tętno rosło między 15. a 45. min o 11%, a w chłodzie o 2% [23].
- W maratonie procent VO₂max spadał, choć tętno stało w miejscu [24]. Samo
  tętno nie powie więc, że ktoś słabnie.

*W aplikacji:* „Koszt tej samej pracy” w wysiłkach od 40 min: od kiedy jest
wyższy o 5% i ile wynosi pod koniec.

**Góry.** Biegacze górscy w drugiej połowie wyraźnie zwalniali, a tętno im nie
rosło, inaczej niż na asfalcie [25]. Po 90 min w terenie słabły głównie
podejścia, a zejścia nie [26]. *W aplikacji:* bez dryfu i wydajności
z prędkości; za to teren rozłożony na części i podobne podejścia obok siebie.

**Oddech** reaguje na zmianę wysiłku od razu i mocno wiąże się z odczuwanym
ciężarem, inaczej niż tętno [27], [28]. *W aplikacji:* osobny widok
w interwałach, jeśli pas go mierzy.

## Sam pomiar

- Czujnik na nadgarstku przy ruchu myli się średnio o 30% bardziej niż
  w spoczynku i bywa, że łapie rytm kroków zamiast tętna [29]. W przeglądzie
  średni błąd na bieżni był bliski zera, a na rowerze ok. 5 uderzeń [30].
- Wzory na tętno maksymalne mylą się u biegaczy i kolarzy o 9–10 uderzeń [31].
  W pływaniu jest ono o ok. 7 niższe niż w biegu [32].

*W aplikacji:* uwaga, gdy pas i nadgarstek się nie zgadzają, gdy tętno
przeskakuje na tempo kroków albo nagle na inny poziom, gdy brakuje pomiaru
i gdy maksymalne w strefach jest za niskie. Tętna maksymalnego program nie
zgaduje.

## Skąd są gotowe schematy

| Schemat | Skąd |
|---|---|
| Norweski 4 × 4, przerwa 3 min | interwały przy 90–95% i przerwy przy 70% tętna maksymalnego [33]; rozgrzewka 6 min i rozchodzenie 9 min z treningu autora |
| 4 × 8 min, przerwa 2 min | [15], przerwy z [34] |
| 10 × 1 min, przerwa 1 min | ok. 90% tętna maksymalnego [35] |
| 30/15 w seriach po 12, przerwa 3 min | [36]; tam było 5 serii, tutaj są 3, żeby całość trwała poniżej godziny |
| Ciągłe 20 min | najkrótszy ciągły wysiłek, w którym aplikacja liczy dryf |

Czas rozgrzewki i rozchodzenia w pozostałych jest przyjęty. Każdy schemat
można zmienić i zapisać pod własną nazwą.

## Czego świadomie nie ma

- **Stałych czasowych i modelu tętna.** Dopasowane krzywe spadku nie mówiły
  nic o wydolności [6]. Model z kajakarstwa działał dobrze dopiero wtedy, gdy
  jego parametry zmieniały się w trakcie [37], więc nie da się z niego
  odczytać jednej liczby.
- **HRV.** Pliki treningów nie mają odstępów między uderzeniami.
- **VO₂max ze stosunku tętna maksymalnego do spoczynkowego.** Raz wypadł
  dobrze [38], ale nie pokazał poprawy, którą wykryło badanie po
  8 tygodniach [39].
- **Kosztu energii na wędrówce.** Wzór wojskowy LCDA jest dokładny na bieżni
  [40]. Sprawdziłem go na prawdziwych wędrówkach: na łatwych szlakach
  tłumaczył 76–80% zmian tętna, a na trudnych 0–40%, bo nie widzi kamieni,
  wspinania i plecaka.
- **Ocen Garmina** (VO₂max, czas odpoczynku) z nieopisanych pól pliku. Ich
  znaczenie trzeba by zgadywać, a użytkownik i tak widzi je w Garmin Connect.

## Źródła

1. Shushan T i in. Submaximal fitness test in team sports: a systematic
   review and meta-analysis of exercise heart rate measurement properties.
   Sports Med Open 2023. <https://doi.org/10.1186/s40798-023-00564-w>
2. (S) Lamberts RP, Lambert MI. Day-to-day variation in heart rate at
   different levels of submaximal exertion. J Strength Cond Res 2009.
   <https://doi.org/10.1519/JSC.0b013e3181a2dcdc>
3. (S) Vesterinen V i in. Heart rate-running speed index may be an efficient
   method of monitoring endurance training adaptation. J Strength Cond Res
   2014. <https://doi.org/10.1519/JSC.0000000000000349>
4. (S) Roete AJ i in. A systematic review on markers of functional
   overreaching in endurance athletes. Int J Sports Physiol Perform 2021.
   <https://doi.org/10.1123/ijspp.2021-0024>
5. (S) Bellenger CR i in. Monitoring athletic training status through
   autonomic heart rate regulation. Sports Med 2016.
   <https://doi.org/10.1007/s40279-016-0484-2>
6. (S) Mongin D i in. Heart rate recovery to assess fitness: comparison of
   different calculation methods. Res Sports Med 2023.
   <https://doi.org/10.1080/15438627.2021.1954513>
7. (S) Lamberts RP i in. Changes in heart rate recovery after high-intensity
   training in well-trained cyclists. Eur J Appl Physiol 2009.
   <https://doi.org/10.1007/s00421-008-0952-y>
8. Buchheit M. Monitoring training status with HR measures: do all roads lead
   to Rome? Front Physiol 2014. <https://doi.org/10.3389/fphys.2014.00073>
9. Molina-Garcia P i in. Validity of estimating the maximal oxygen
   consumption by consumer wearables. Sports Med 2022.
   <https://doi.org/10.1007/s40279-021-01639-y>
10. (S) Swain DP, Leutholtz BC. Heart rate reserve is equivalent to %VO2
    reserve, not to %VO2max. Med Sci Sports Exerc 1997.
    <https://doi.org/10.1097/00005768-199703000-00018>
11. (S) Swain DP i in. Validation of a new method for estimating VO2max based
    on VO2 reserve. Med Sci Sports Exerc 2004.
    <https://doi.org/10.1249/01.mss.0000135774.28494.19>
12. von Schaumburg L i in. Submaximal testing to estimate aerobic capacity
    using a Matrix C5x stepmill. J Hum Kinet 2022.
    <https://doi.org/10.2478/hukin-2022-0055>
13. (S) Teh KC, Aziz AR. Heart rate, oxygen uptake, and energy cost of
    ascending and descending the stairs. Med Sci Sports Exerc 2002.
    <https://doi.org/10.1097/00005768-200204000-00021>
14. (S) Bassett DR i in. Energy cost of stair climbing and descending on the
    college alumnus questionnaire. Med Sci Sports Exerc 1997.
    <https://doi.org/10.1097/00005768-199709000-00019>
15. (S) Seiler S i in. Adaptations to aerobic interval training. Scand J Med
    Sci Sports 2013. <https://doi.org/10.1111/j.1600-0838.2011.01351.x>
16. (S) Moholdt T i in. The higher the better? Interval training intensity in
    coronary heart disease. J Sci Med Sport 2014.
    <https://doi.org/10.1016/j.jsams.2013.07.007>
17. Fleckenstein D i in. Faster intervals, faster recoveries. Front Sports Act
    Living 2024. <https://doi.org/10.3389/fspor.2024.1507957>
18. (S) Morales-Palomo F i in. Cardiovascular drift during training for
    fitness in patients with metabolic syndrome. Med Sci Sports Exerc 2017.
    <https://doi.org/10.1249/MSS.0000000000001139>
19. Smyth B i in. Decoupling of internal and external workload during
    a marathon. Sports Med 2022. <https://doi.org/10.1007/s40279-022-01680-5>
20. Matomäki P i in. Durability is improved by both low and high intensity
    endurance training. Front Physiol 2023.
    <https://doi.org/10.3389/fphys.2023.1128111>
21. (S) Maunder E i in. The importance of ‘durability’ in the physiological
    profiling of endurance athletes. Sports Med 2021.
    <https://doi.org/10.1007/s40279-021-01459-0>
22. Hunter B i in. Durability as an index of endurance exercise performance.
    Exp Physiol 2025. <https://doi.org/10.1113/EP092120>
23. (S) Lafrenz AJ i in. Effect of ambient temperature on cardiovascular drift
    and maximal oxygen uptake. Med Sci Sports Exerc 2008.
    <https://doi.org/10.1249/MSS.0b013e3181666ed7>
24. (S) Billat V i in. Heart rate does not reflect the %VO2max in recreational
    runners during the marathon. Int J Environ Res Public Health 2022.
    <https://doi.org/10.3390/ijerph191912451>
25. (S) Best A, Braun B. Using a novel data resource to explore heart rate
    during mountain and road running. Physiol Rep 2017.
    <https://doi.org/10.14814/phy2.13256>
26. (S) Lloria-Varella J i in. Assessing physiological durability in trail
    runners. Int J Sports Physiol Perform 2025.
    <https://doi.org/10.1123/ijspp.2025-0307>
27. Nicolò A i in. Respiratory frequency during exercise: the neglected
    physiological measure. Front Physiol 2017.
    <https://doi.org/10.3389/fphys.2017.00922>
28. (S) Nicolò A i in. Respiratory frequency as a marker of physical effort
    during high-intensity interval training in soccer players. Int J Sports
    Physiol Perform 2020. <https://doi.org/10.1123/ijspp.2019-0028>
29. Bent B i in. Investigating sources of inaccuracy in wearable optical heart
    rate sensors. NPJ Digit Med 2020.
    <https://doi.org/10.1038/s41746-020-0226-6>
30. (S) Zhang Y i in. Validity of wrist-worn photoplethysmography devices to
    measure heart rate. J Sports Sci 2020.
    <https://doi.org/10.1080/02640414.2020.1767348>
31. (S) Kasiak PS i in. Validity of the maximal heart rate prediction models
    among runners and cyclists. J Clin Med 2023.
    <https://doi.org/10.3390/jcm12082884>
32. (S) Olstad BH i in. Maximal heart rate for swimmers. Sports 2019.
    <https://doi.org/10.3390/sports7110235>
33. (S) Helgerud J i in. Aerobic high-intensity intervals improve VO2max more
    than moderate training. Med Sci Sports Exerc 2007.
    <https://doi.org/10.1249/mss.0b013e3180304570>
34. (S) Seiler S, Sylta Ø. How does interval-training prescription affect
    physiological and perceptual responses? Int J Sports Physiol Perform 2017.
    <https://doi.org/10.1123/ijspp.2016-0464>
35. (S) Little JP i in. Low-volume high-intensity interval training reduces
    hyperglycemia. J Appl Physiol 2011.
    <https://doi.org/10.1152/japplphysiol.00921.2011>
36. (S) Rønnestad BR i in. Superior physiological adaptations after
    a microcycle of short intervals versus long intervals in cyclists. Int
    J Sports Physiol Perform 2021. <https://doi.org/10.1123/ijspp.2020-0647>
37. Jasper M i in. Modelling heart rate dynamics in relation to speed and power
    output in sprint kayaking. Eur J Sport Sci 2025.
    <https://doi.org/10.1002/ejsc.12185>
38. (S) Uth N i in. Estimation of VO2max from the ratio between HRmax and
    HRrest. Eur J Appl Physiol 2004.
    <https://doi.org/10.1007/s00421-003-0988-y>
39. (S) Esco MR i in. Tracking changes in maximal oxygen consumption with the
    heart rate index in female collegiate soccer players. J Hum Kinet 2014.
    <https://doi.org/10.2478/hukin-2014-0065>
40. Looney DP i in. Graded walking energetics under cold strain. Med Sci
    Sports Exerc 2025. <https://doi.org/10.1249/MSS.0000000000003664>
