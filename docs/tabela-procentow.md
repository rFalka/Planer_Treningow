# Tabela % 1RM i skala RIR/RPE: skąd liczby i na ile pewne

Dwa narzędzia z wersji 0.5.0: „Tabela % 1RM” i „RIR i RPE”.

## Tabela % 1RM

Tabela ma dwa widoki do przełączania:

- **od procentu**: ile powtórzeń do upadku robi się z ciężarem od 50 do 100%
  1RM,
- **od powtórzeń**: jaki procent 1RM odpowiada od 1 do 12 powtórzeniom
  z zapasem od RIR 0 do 4, a po przełączeniu od RPE 10 do 6.

Po wpisaniu 1RM obok procentów są kilogramy, zaokrąglone do 0,5.

### Wzór

Oba widoki liczą wzorem Epleya, tym samym co kalkulator 1RM, podpowiedź
ciężaru i szacunek w Postępach: 1RM = ciężar × (1 + powtórzenia / 30). Zapas
dolicza się do powtórzeń, więc 5 powtórzeń z RIR 2 to tyle co 7 do upadku,
czyli 81%. Gdyby tabela miała własne liczby, plan ułożony z niej nie
zgadzałby się z resztą aplikacji.

### Zakres z badań

Wzór daje jedną liczbę, a ludzie różnią się bardzo. Dlatego obok jest zakres,
w którym mieści się mniej więcej dwie trzecie osób. Pochodzi z metaregresji
952 testów z 269 badań, na 7289 osobach [1]:

| % 1RM | Średnio powtórzeń | Rozrzut (odchylenie) | Zakres w aplikacji | Wzór |
|---|---|---|---|---|
| 90 | 5 | 1,9 | 3–7 | 3 |
| 80 | 10 | 2,5 | 7–13 | 8 |
| 70 | 15 | 3,3 | 12–18 | 13 |
| 60 | 20 | 4,4 | 16–24 | 20 |
| 50 | 26 | 5,8 | 20–32 | 30 |

- Średnie dla 90 i 70% oraz rozrzut przy 80 i 60% przeczytałem w samej pracy.
  Rozrzut między nimi i poza nimi jest z krzywej, którą autorzy do niego
  dopasowali.
- Średnie dla pozostałych procentów są w pracy na rysunku, którego nie udało
  mi się otworzyć. Wziąłem je z dwóch stron, które go cytują i podają te same
  liczby [2, 3].
- Średnia zależy też od ćwiczenia: przy 80% wychodziło 8,8 powtórzenia
  w wyciskaniu leżąc i 13,1 w wypychaniu nóg [1]. Zakres w tabeli nie jest
  więc osobny dla każdego ćwiczenia.
- Wzór jest przy ciężarach od 65% w górę ostrożniejszy niż średnia: tyle
  powtórzeń zrobi większość ludzi. Przy 60% zgadza się ze średnią, a przy
  lżejszych ciężarach daje więcej, więc tam bardziej liczy się zakres.

## RIR i RPE

Skala RPE dla treningu siłowego opisuje zapas powtórzeń [4]: RPE 10 to zero,
RPE 9 to jedno, a RPE 8 to dwa powtórzenia. Przelicznik odejmuje więc RPE od
dziesięciu i zamienia cały zapis z planu, np. `7-8-9` na `3-2-1`, w obie
strony. Wynik ma postać, którą rozumie kreator.

- **Połówki**, np. RPE 8,5, znaczą „jedno na pewno, może dwa”. Przelicznik
  podaje te powtórzenia, których jest się pewnym, i mówi o tym pod wynikiem.
- **Poniżej RPE 5** skala nie opisuje zapasu, tylko lekki wysiłek [4, 5],
  więc przelicznik takich liczb nie przyjmuje.
- **Seria do upadku** (`A` albo `AMRAP`) to RIR 0 i RPE 10.

Zapas ocenia się na oko, a błąd ma kierunek: w przeglądzie badań na 414
osobach ludzie robili średnio o jedno powtórzenie więcej, niż przewidywali
[6]. Gdy ktoś wpisuje RIR 2, mógłby zwykle zrobić trzy. Oceny były
trafniejsze w seriach do 12 powtórzeń, a staż ich nie zmieniał [6]. Tylko przy
próbie na 1RM doświadczeni podawali RPE bliższe dziesięciu niż początkujący
[4, 7].

## Źródła

Pracę [1] i opis skali [5] przeczytałem w całości w PubMed Central, a [4, 6,
7] znam ze streszczeń w PubMed.

1. Nuzzo JL i in. Maximal number of repetitions at percentages of the one
   repetition maximum: a meta-regression and moderator analysis of sex, age,
   training status, and exercise. Sports Med 2024.
   <https://doi.org/10.1007/s40279-023-01937-7>
2. Stronger Mobile App, tabela procentów z powołaniem na [1].
   <https://strongermobileapp.com/tools/lifting-percentage-chart>
3. Well Fit Insider, tabela RPE z powołaniem na [1].
   <https://wellfitinsider.com/workout-tips/rpe-percentage-chart/>
4. Zourdos MC i in. Novel resistance training-specific rating of perceived
   exertion scale measuring repetitions in reserve. J Strength Cond Res 2016.
   <https://doi.org/10.1519/JSC.0000000000001049>
5. Helms ER i in. Application of the repetitions in reserve-based rating of
   perceived exertion scale for resistance training. Strength Cond J 2016.
   <https://doi.org/10.1519/SSC.0000000000000218>
6. Halperin I i in. Accuracy in predicting repetitions to task failure in
   resistance exercise. Sports Med 2022.
   <https://doi.org/10.1007/s40279-021-01559-x>
7. Ormsbee MJ i in. Efficacy of the repetitions in reserve-based rating of
   perceived exertion for the bench press in experienced and novice benchers.
   J Strength Cond Res 2019. <https://doi.org/10.1519/JSC.0000000000001901>
