# Planer Treningów

Aplikacja, która prowadzi przez trening rozpisany przez trenera: pokazuje
kolejne ćwiczenia, odlicza czas i przerwy, zapisuje wyniki serii. Napisana we
Flutterze (język Dart). Wydania zawierają paczki na Windows i Androida. Projekt
ma też platformę iOS, ale ta wersja nie była jeszcze budowana.

Wersja końcowa jest opisana w
[docs/docelowa-funkcjonalnosc.md](docs/docelowa-funkcjonalnosc.md).

## Co potrafi aplikacja

**Trening**

- przebieg treningu: ćwiczenia przesuwane w bok, od rozgrzewki do końca,
- odliczanie ćwiczeń na czas,
- przerwa, która rusza sama po zapisaniu serii i zajmuje cały ekran: można ją
  przedłużyć, pominąć albo zwinąć do paska, a koniec sygnalizuje dźwięk
  i wibracja; osobna przerwa przy zmianie strony,
- superserie: po zapisaniu serii aplikacja prowadzi do drugiego ćwiczenia
  i z powrotem, aż skończą się serie,
- serie rozgrzewkowe z ciężarem wyliczonym z ciężaru docelowego,
- zapis serii: powtórzenia, czas lub długości toru, do tego ciężar i RIR/SIR,
- uwagi trenera i objaśnienie tempa pod ikoną ⓘ,
- historia ukończonych treningów zapisana na urządzeniu.

**Wygląd**

- cztery motywy (jasny, piaskowy, grafitowy, czarny) albo dopasowanie do
  ustawienia systemu,
- paleta 12 kolorów, osobno dla przycisków i dla odliczania.

**Kreator**

- własne plany, treningi i ćwiczenia: dodawanie, zmiana, kolejność, powielanie,
  usuwanie (także wszystkich ćwiczeń naraz) z możliwością cofnięcia,
- zapis taki jak w planach PDF: `8-10`, `20x1`, `2-2-1`, `3 min`,
  `10 bar, 6 @ 60%, 3 @ 80%`,
- superserie: osobny przycisk, wspólna ramka na liście, łączenie gotowych
  ćwiczeń i rozłączanie,
- wklejanie z PDF całej tabeli rozgrzewki, serii rozgrzewkowych i uwag,
- podpowiedzi ćwiczeń użytych w innych planach i kopiowanie rozgrzewki,
- dwa przykładowe plany, które można skopiować i zmienić.

Jeszcze nie ma: wykresów postępów, interwałów i udostępniania kodem. Serie
ćwiczeń jednostronnych zapisuje się raz dla obu stron.

## Uruchomienie gotowej paczki

Paczki są w zakładce **Releases** repozytorium.

| Platforma | Plik | Jak uruchomić |
|---|---|---|
| Windows 10/11 (64-bit) | `PlanerTreningow-vX.Y.Z-windows-x64.zip` | rozpakuj całe archiwum i uruchom `planer_treningow.exe` |
| Android 7.0 lub nowszy | `PlanerTreningow-vX.Y.Z-android.apk` | pobierz na telefon, otwórz i zezwól na instalację z tego źródła |

Program nie jest podpisany certyfikatem, więc Windows może pokazać okno
SmartScreen. Wybierz wtedy **Więcej informacji → Uruchom mimo to**.

## Budowanie i testy

Potrzebny jest [Flutter](https://docs.flutter.dev/get-started/install) 3.50.3.
Do wersji na Windows dodatkowo Visual Studio ze składnikiem „Programowanie
aplikacji klasycznych w języku C++”, a do wersji na Androida Android SDK.

```sh
flutter pub get               # pobranie zależności
flutter run -d windows        # uruchomienie na komputerze
flutter test                  # wszystkie testy
flutter build windows         # program w build/windows/x64/runner/Release
flutter build apk             # aplikacja na Androida
```

## Pipeline'y

| Plik | Kiedy się uruchamia | Co robi |
|---|---|---|
| [test.yml](.github/workflows/test.yml) | push na `main` | analiza, testy, próbne paczki |
| [release.yml](.github/workflows/release.yml) | tag `vX.Y.Z` | to samo, a potem wydanie w GitHub Releases |
| [build.yml](.github/workflows/build.yml) | wywoływany przez oba powyższe | wspólne kroki budowania |

Wydanie nowej wersji:

```sh
git tag vX.Y.Z
git push origin vX.Y.Z
```

Numer wersji w nazwie paczki i w aplikacji pochodzi z tagu.

## Budowa kodu

| Katalog | Zawartość |
|---|---|
| `lib/domain/` | zasady treningu w czystym Darcie, bez zależności od Fluttera |
| `lib/data/` | odczyt i zapis planów oraz historii w plikach JSON |
| `lib/ui/` | ekrany i widżety |
| `lib/ui/editor/` | kreator planów |
| `assets/plans/` | przykładowe plany |
| `assets/fonts/` | krój Inter na licencji SIL Open Font License |
| `test/` | testy w takim samym układzie katalogów |

### Diagram klas

```mermaid
classDiagram
    direction TB

    class TrainingPlan {
        +String id
        +String name
        +List~Workout~ workouts
        +copyWith() TrainingPlan
    }
    class Workout {
        +String name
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
        +Duration rest
        +Duration sideRest
        +String group
        +List~int~ reserveTargets
        +Measure measure*
        +String goal*
        +int suggestedValue*
        +String pace
        +Duration countdown
        +RampUp rampUp
        +String target
        +reserveForSet(index) int
        +checkResult(result)
        +withGroup(group)* Exercise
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
    }
    class TimedExercise {
        +Duration duration
    }
    class DistanceExercise {
        +IntRange lengths
        +int lengthMeters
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
        +String label*
        +weightFor(targetKg, barKg)* double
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
        -List results
        -Map targetWeights
        -bool isFinished
        +logSet(stepIndex, result)
        +undoLastSet(stepIndex) SetResult
        +setTargetWeight(stepIndex, kilograms)
        +nextStepAfter(stepIndex) int
        +stepAfterSet(stepIndex) int
        +finish(finishedAt) CompletedWorkout
    }
    class CompletedWorkout {
        +String workoutName
        +List~ExerciseLog~ logs
        +Duration duration
    }
    class ExerciseLog {
        +String exerciseName
        +List~SetResult~ results
    }
    class SetResult {
        +Measure measure
        +int value
        +double weightKg
        +int reserve
        +String summary
    }
    class Countdown {
        -Duration elapsedBefore
        -DateTime startedAt
        +Duration remaining
        +start()
        +pause()
        +reset()
        +extend(by)
    }
    class CountdownController {
        -Countdown countdown
        -Timer timer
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
    class JsonFileStore {
        -Future last
        +readAll(decode) List
        +write(name, json)
        +delete(name)
    }
    class HistoryRepository {
        <<interface>>
        +loadAll() List~CompletedWorkout~
        +add(workout)
    }
    class Appearance {
        +AppStyle style
        +AccentColor actions
        +AccentColor timer
        +styleFor(systemIsDark) AppStyle
        +withStyle(style) Appearance
    }
    class AppearanceController {
        -Appearance current
        +load(repository)$ AppearanceController
        +change(appearance)
    }
    class AppearanceRepository {
        <<interface>>
        +load() Appearance
        +save(appearance)
    }
    class AppException {
        <<sealed>>
        +String message
    }

    TrainingPlan *-- "0..*" Workout
    Workout *-- "0..*" WorkoutStep
    WorkoutStep *-- Exercise
    Exercise <|-- StrengthExercise
    Exercise <|-- TimedExercise
    Exercise <|-- DistanceExercise
    StrengthExercise *-- IntRange
    StrengthExercise *-- Tempo
    StrengthExercise *-- "0..1" RampUp
    RampUp *-- "1..*" RampSet
    RampSet *-- RampLoad
    RampLoad <|-- BarLoad
    RampLoad <|-- BodyweightLoad
    RampLoad <|-- PercentLoad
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
    CountdownController *-- Countdown
    PlanRepository <|.. AssetPlanRepository
    PlanRepository <|-- EditablePlanRepository
    EditablePlanRepository <|.. FilePlanRepository
    HistoryRepository <|.. FileHistoryRepository
    FilePlanRepository *-- JsonFileStore
    FileHistoryRepository *-- JsonFileStore
    AppearanceRepository <|.. FileAppearanceRepository
    FileAppearanceRepository *-- JsonFileStore
    AppearanceController o-- AppearanceRepository
    AppearanceController *-- Appearance
    PlanRepository ..> TrainingPlan
    HistoryRepository ..> CompletedWorkout
    AppException <|-- ValidationException
    AppException <|-- SessionStateException
    AppException <|-- StorageException
```

## Mapa koncepcji obiektowych

| Koncepcja | Klasy i pliki | Uzasadnienie |
|---|---|---|
| **Hermetyzacja** | `WorkoutSession` ([workout_session.dart](lib/domain/workout_session.dart)), `Countdown` ([countdown.dart](lib/domain/countdown.dart)) | Wyniki treningu są prywatne i zmieniają się tylko przez `logSet` i `undoLastSet`. Te metody nie dopuszczą serii ponad plan, wyniku w rozgrzewce ani zmiany po zakończeniu. Sesja sama wie, dokąd prowadzi superseria (`nextStepAfter`, `stepAfterSet`), więc ekran tylko pyta o następny krok. Na zewnątrz wychodzą listy tylko do odczytu. Plany są niezmienne: kreator tworzy nowy plan po każdej zmianie, więc cofnięcie to powrót do poprzedniego. |
| **Abstrakcja** | `PlanRepository`, `EditablePlanRepository` ([plan_repository.dart](lib/data/plan_repository.dart)), `HistoryRepository` ([history_repository.dart](lib/data/history_repository.dart)), `AppearanceRepository` ([appearance_repository.dart](lib/data/appearance_repository.dart)) | Ekrany nie wiedzą, skąd są dane. Przykładowe plany są tylko do odczytu, a własne można też zapisywać, więc kompilator nie pozwoli zmienić przykładowych. Testy podstawiają dane w pamięci. |
| **Dziedziczenie** | `Exercise` → `StrengthExercise`, `TimedExercise`, `DistanceExercise` ([exercise.dart](lib/domain/exercise.dart)); `RampLoad` → `BarLoad`, `BodyweightLoad`, `PercentLoad` ([ramp_up.dart](lib/domain/ramp_up.dart)) | Serie, przerwa, RIR i ich walidacja są wspólne. Klasy pochodne dodają tylko to, co je różni: powtórzenia i tempo, czas albo długości toru. Obciążenie serii rozgrzewkowej ma trzy rodzaje, bo tak zapisują je plany. |
| **Polimorfizm** | `RampLoad.weightFor` wywoływane w `RampUp.weightsFor` ([ramp_up.dart](lib/domain/ramp_up.dart)); `Exercise.goal`, `measure`, `countdown`, `pace` używane w [exercise_page.dart](lib/ui/widgets/exercise_page.dart) i [set_form.dart](lib/ui/widgets/set_form.dart) | Każdy rodzaj obciążenia sam wylicza swój ciężar. Strona ćwiczenia działa na typie `Exercise` i dobiera pola formularza oraz tarczę odliczania bez sprawdzania klasy. Klasa jest `sealed`, więc o nowym rodzaju kompilator przypomni tam, gdzie trzeba go obsłużyć: w zapisie do pliku i w kreatorze. |
| **Kompozycja** | `TrainingPlan` → `Workout` → `WorkoutStep` → `Exercise` ([workout.dart](lib/domain/workout.dart)), `CountdownController` → `Countdown` ([countdown_controller.dart](lib/ui/countdown_controller.dart)), repozytoria plikowe → `JsonFileStore` ([json_file_store.dart](lib/data/json_file_store.dart)) | Plan składa się z treningów, a trening z ćwiczeń, tak jak w prawdziwym planie. Kontroler zawiera odliczanie, zamiast po nim dziedziczyć, dzięki czemu logika czasu nie zależy od Fluttera. Bezpieczny zapis pliku jest w jednej klasie, z której korzystają plany, historia i wygląd. |
| **Obsługa błędów** | `AppException` i trzy klasy pochodne ([errors.dart](lib/domain/errors.dart)) | Każdy błąd ma komunikat dla użytkownika. Formularz pokazuje go przy polach, a [async_content.dart](lib/ui/widgets/async_content.dart) z przyciskiem ponowienia. Kreator nie ma własnych reguł: pokazuje przy polach komunikaty warstwy domenowej. Nieudany zapis można ponowić bez utraty danych. |

## Rejestr użycia LLM

Kod wygenerował Claude na podstawie wymagań i planów treningowych autora. Wpisy podają, jak sprawdzono działanie. Własne zmiany i przegląd kodu
autor dopisuje na bieżąco.

| Plik / fragment | Narzędzie | Do czego użyto i jak zweryfikowano |
|---|---|---|
| `lib/domain/` | Claude | Kod wygenerowany w całości, użyty bez zmian. Sprawdzony testami jednostkowymi z `test/domain/`, w tym przypadkami brzegowymi i błędnymi danymi. |
| `lib/data/` | Claude | Kod wygenerowany w całości, użyty bez zmian. Sprawdzony testami z `test/data/`, w tym na uszkodzonych plikach. |
| `lib/ui/`, `lib/main.dart` | Claude | Kod wygenerowany w całości, użyty bez zmian. Sprawdzony testami z `test/ui/` i przejściem treningu w uruchomionej aplikacji. Autor sprawdził ręcznie paczkę v0.0.1 na Windows: odliczanie, zapis serii, przerwę i historię po ponownym uruchomieniu. |
| wygląd: `lib/ui/theme.dart`, `lib/ui/palette.dart`, `lib/ui/widgets/` | Claude | Autor wybrał kierunek z trzech zestawów makiet, zdecydował o wielkości cyfr i działaniu przerwy oraz zaproponował wybór motywu i kolorów. Kontrast każdego połączenia motywu z kolorem sprawdza `test/ui/theme_test.dart`, a układ na małym ekranie `test/ui/app_test.dart`. |
| `lib/ui/editor/` | Claude | Kreator wygenerowany w całości, użyty bez zmian. Sprawdzony testami z `test/ui/editor_test.dart` i wpisaniem treningu z prawdziwego planu w uruchomionej aplikacji. Autor testował ręcznie paczkę v0.1.1 i zgłosił uwagi, z których powstały: odczyt tabeli wklejonej wprost z planu, superserie, przerwa między stronami i poprawka błędu RIR. |
| `assets/plans/*.json` | Claude | Przepisanie treningów z PDF-ów autora. Serie, powtórzenia, tempo, RIR i przerwy porównane z oryginałem. |
| `test/` | Claude | Testy wygenerowane w całości. |
| `.github/workflows/` | Claude | Konfiguracja wygenerowana w całości. Składnia sprawdzona programem actionlint. |
| `android/`, `ios/`, `windows/` | Claude | Szkielet z polecenia `flutter create`. Zmienione: nazwa aplikacji, rozmiar okna, ikona (narysowana skryptem) oraz dźwięk i wibracja w `MainActivity.kt`. |
| `README.md`, `docs/` | Claude | Tekst wygenerowany na podstawie wymagań autora i kodu. |
