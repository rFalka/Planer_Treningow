# Przewyższenie na schodach: z poziomu na metry

Aplikacja liczy, ile metrów w górę daje trening na schodach ruchomych. Wzór
jest prosty: kroki na minutę × czas × wysokość stopnia. Wysokość stopnia
podają producenci. Trudniejsze jest tempo, bo ćwiczący zna z ekranu poziom,
a producenci publikują zwykle tylko najwolniejsze i najszybsze tempo, bez
tabeli dla poziomów pośrednich.

Dlatego są dwa sposoby:

- **dokładny**: ćwiczący wpisuje kroki na minutę z ekranu maszyny,
- **przybliżony**: ćwiczący wpisuje sam poziom, a aplikacja bierze tempo
  proporcjonalnie między znanymi poziomami i pisze przy wyniku „ok.”.

Przykład dla Technogym Climb na poziomie 8 przez 10 minut: tempo to
24 + 7/11 × (106 − 24) ≈ 76 kroków na minutę, czyli 76 × 10 × 0,206 m ≈ 157 m.

## Dane w aplikacji

| Maszyna | Kroki na minutę | Poziomy | Stopień | Źródło |
|---|---|---|---|---|
| Technogym Climb (Excite 1000, Artis, Live) | 24–165, a na poziomie 12: 106 | 1–30 | 20,6 cm | [1], [2] |
| StairMaster Gauntlet, StepMill, 8G | 24–162 | 1–20 | 20,3 cm | [3] |
| StairMaster 10G | 24–190 | 1–25 | 20,3 cm | [4] |
| Matrix ClimbMill (Endurance, C3x, C7x) | 24–162 | 1–25 | 20,3 cm | [5], [3] |
| Matrix ClimbMill C50 | 24–137 | 1–25 | 14,3 cm | [6] |
| Life Fitness PowerMill | 12–185 | 0–25 | 19 cm | [7] |
| Star Trac StairClimber | 24–190 | 1–25 | 20 cm | bez zapisanego adresu |
| Precor StairClimber | ekran pokazuje kroki na minutę | – | 20 cm | [8], [9] |
| Inne schody | trzeba wpisać kroki z ekranu | – | 20 cm | przyjęte |

## Co jest niepewne

- **Technogym Excite Climb 1000, do poprawienia.** Producent podaje zakres
  24–165 kroków na minutę dla całej rodziny Climb [1]. Tempo 106 na poziomie
  12 i stopień 20,6 cm pochodzą z instrukcji modelu Excite Climb Advanced
  LED [2], w części o klasie dokładności. Te trzy punkty nie leżą na jednej
  prostej, więc aplikacja liczy osobno poziomy 1–12 i 12–30. Autor, który
  zna tę maszynę, mówi, że w środku skali to za szybko
  ([niżej](#do-sprawdzenia-technogym-excite-climb-1000)).
- **Matrix C3x i C7x.** Zakres tempa jest potwierdzony dla modelu Endurance
  [5]. Dla C3x i C7x znalazłem tylko liczbę poziomów i wymiar stopnia [3],
  a tempo przyjąłem takie samo.
- **Star Trac.** Liczby pochodzą z wyszukiwania, w którym nie zapisałem
  adresu strony. Zgadzają się z StairMaster 10G, który robi ta sama firma,
  ale warto je potwierdzić.
- **Tempo między skrajnymi poziomami** na maszynach poza Technogym jest
  założeniem, że każdy poziom dodaje tyle samo kroków.
- Wyniki [1]–[9] to fragmenty kart i stron pokazane przez wyszukiwarkę,
  a nie całe dokumenty.

## Do sprawdzenia: Technogym Excite Climb 1000

Autor ćwiczy na tej maszynie i 23 grudnia 2026 podał z pamięci: poziom 30 to
165 kroków na minutę, a od 80 kroków w górę każdy poziom dodaje ok. 5.
Dokładne liczby odczyta na siłowni. Do tego czasu tabela w aplikacji zostaje
bez zmian, więc przewyższenie liczone z samego poziomu wychodzi za duże:

| Poziom | Aplikacja | Z pamięci autora | Przewyższenie |
|---|---|---|---|
| 13 | 109 | 80 | o 37% za duże |
| 15 | 116 | 90 | o 29% za duże |
| 20 | 132 | 115 | o 15% za duże |
| 25 | 149 | 140 | o 6% za duże |
| 30 | 165 | 165 | zgodne |

Prosta od 24 kroków na poziomie 1 do 165 na poziomie 30 daje 4,9 kroku na
poziom i różni się od wartości autora najwyżej o 3 kroki. Zawyża więc
najpewniej jeden punkt, 106 na poziomie 12, wzięty z instrukcji innego modelu.

Co zostało:

1. Odczytać z ekranu maszyny kroki na minutę na poziomach 1, 5, 10, 12, 13,
   15, 20, 25 i 30.
2. Wpisać je do `technogymClimb` w `lib/domain/stair_machine.dart` i poprawić
   ten dokument: tabelę danych, przykład i część „Co jest niepewne”.
3. Zdecydować, czy Artis i Live mają te same poziomy. Teraz dzielą tabelę
   z Climb 1000.

Dokładne przewyższenie daje już teraz wpisanie kroków na minutę z ekranu przy
wyniku. Analiza plików `.fit` tej tabeli nie używa, bo liczy kroki z zegarka.

## Źródła

1. Technogym, karta Excite+ Climb:
   <https://www.technogym.com/marketing-support/download/E0CE4FCE-29AA-4170-9CF7-3AD795525CEF>
2. Instrukcja Technogym Excite Climb Advanced LED (DEE83LB):
   <https://www.insportline.eu/upload/file/DEE83LB_manual_Fitness_Stairs_TechnoGym_Excite_Climb_Advanced_LED_EN.pdf>
3. Fitness Superstore, porównanie Matrix ClimbMill, StairMaster Gauntlet
   i Life Fitness PowerMill:
   <https://www.fitnesssuperstore.com/pages/matrix-climbmill-vs-stairmaster-gauntlet-stepmill-vs-life-fitness-powermill-climbers>
4. Fitness Superstore, tabela modeli StairMaster:
   <https://fitnesssuperstore.com/Articles.asp?ID=810>
5. Performance Health, karta Endurance ClimbMill:
   <https://www.performancehealth.com/amfile/file/download/file/5170/product/143056/>
6. Johnson Fitness, Matrix C50 ClimbMill:
   <https://uk.johnsonfitness.com/products/matrix-c50-climbmill-with-console-options-xr-xer-xir-xur>
7. Life Fitness, PowerMill Climber:
   <https://www.lifefitness.com/en-gb/catalog/cardio/climbers/powermill-climber>
8. Precor, karta SCL 835:
   <https://www.lsuhsc.edu/administration/SupplyChain/docs/C7%20-%20SCL%20835%20Stair%20Climber.pdf>
9. Precor, opis SCL 835 (przyciski „Steps Per Minute”):
   <https://files.precor.com/en-US/products/SCL835>
