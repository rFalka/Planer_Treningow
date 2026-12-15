# Planer Treningów

Aplikacja, która prowadzi przez trening rozpisany przez trenera: pokazuje
kolejne ćwiczenia, odlicza czas i przerwy, zapisuje wyniki serii. Napisana we
Flutterze (język Dart). Wydania zawierają paczki na Windows i Androida. Projekt
ma też platformę iOS, ale ta wersja nie była jeszcze budowana.

Wersja końcowa jest opisana w
[docs/docelowa-funkcjonalnosc.md](docs/docelowa-funkcjonalnosc.md).

## Co działa w v0.1.0

- cztery przykładowe treningi w dwóch planach, przepisane z prawdziwych planów,
- przebieg treningu: ćwiczenia przesuwane w bok, od rozgrzewki do końca,
- odliczanie ćwiczeń na czas i przerw między seriami,
- zapis serii: powtórzenia, czas lub długości toru, do tego ciężar i RIR/SIR,
- uwagi trenera i objaśnienie tempa pod ikoną ⓘ,
- historia ukończonych treningów zapisana na urządzeniu.

Jeszcze nie ma: kreatora treningów, wyliczania serii rozgrzewkowych (są opisane
w uwagach do ćwiczenia), interwałów, udostępniania kodem i wykresów. Serie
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
git tag v0.1.0
git push origin v0.1.0
```

Numer wersji w nazwie paczki i w aplikacji pochodzi z tagu.

## Budowa kodu

| Katalog | Zawartość |
|---|---|
| `lib/domain/` | zasady treningu w czystym Darcie, bez zależności od Fluttera |
| `lib/data/` | odczyt planów z JSON i zapis historii na dysku |
| `lib/ui/` | ekrany i widżety |
| `assets/plans/` | przykładowe plany |
| `test/` | testy w takim samym układzie katalogów |

### Diagram klas

```mermaid
classDiagram
    direction TB

    class TrainingPlan {
        +String name
        +List~Workout~ workouts
    }
    class Workout {
        +String name
        +List~WorkoutStep~ steps
        +int workingSets
        +exercisesIn(phase)
    }
    class WorkoutStep {
        +WorkoutPhase phase
        +Exercise exercise
        +bool recordsResults
    }
    class Exercise {
        <<abstract>>
        +String name
        +int sets
        +Duration rest
        +List~int~ reserveTargets
        +Measure measure*
        +String goal*
        +int suggestedValue*
        +String pace
        +Duration countdown
        +String target
        +reserveForSet(index) int
        +checkResult(result)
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
    class WorkoutSession {
        -List results
        -bool isFinished
        +logSet(stepIndex, result)
        +undoLastSet(stepIndex) SetResult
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
    }
    class CountdownController {
        -Countdown countdown
        -Timer timer
    }
    class PlanRepository {
        <<interface>>
        +loadAll() List~TrainingPlan~
    }
    class HistoryRepository {
        <<interface>>
        +loadAll() List~CompletedWorkout~
        +add(workout)
    }
    class AppException {
        <<sealed>>
        +String message
    }

    TrainingPlan *-- "1..*" Workout
    Workout *-- "1..*" WorkoutStep
    WorkoutStep *-- Exercise
    Exercise <|-- StrengthExercise
    Exercise <|-- TimedExercise
    Exercise <|-- DistanceExercise
    StrengthExercise *-- IntRange
    StrengthExercise *-- Tempo
    DistanceExercise *-- IntRange
    WorkoutSession --> Workout
    WorkoutSession *-- "0..*" SetResult
    WorkoutSession ..> CompletedWorkout : tworzy
    CompletedWorkout *-- "1..*" ExerciseLog
    ExerciseLog *-- "1..*" SetResult
    CountdownController *-- Countdown
    PlanRepository <|.. AssetPlanRepository
    HistoryRepository <|.. FileHistoryRepository
    PlanRepository ..> TrainingPlan
    HistoryRepository ..> CompletedWorkout
    AppException <|-- ValidationException
    AppException <|-- SessionStateException
    AppException <|-- StorageException
```

## Mapa koncepcji obiektowych

| Koncepcja | Klasy i pliki | Uzasadnienie |
|---|---|---|
| **Hermetyzacja** | `WorkoutSession` ([workout_session.dart](lib/domain/workout_session.dart)), `Countdown` ([countdown.dart](lib/domain/countdown.dart)) | Wyniki treningu są prywatne i zmieniają się tylko przez `logSet` i `undoLastSet`. Te metody nie dopuszczą serii ponad plan, wyniku w rozgrzewce ani zmiany po zakończeniu. Na zewnątrz wychodzą listy tylko do odczytu. |
| **Abstrakcja** | `PlanRepository` ([plan_repository.dart](lib/data/plan_repository.dart)), `HistoryRepository` ([history_repository.dart](lib/data/history_repository.dart)) | Ekrany nie wiedzą, skąd są dane. Testy podstawiają historię w pamięci, a kreator i pobieranie planu kodem będą kolejnymi implementacjami. |
| **Dziedziczenie** | `Exercise` → `StrengthExercise`, `TimedExercise`, `DistanceExercise` ([exercise.dart](lib/domain/exercise.dart)) | Serie, przerwa, RIR i ich walidacja są wspólne. Klasy pochodne dodają tylko to, co je różni: powtórzenia i tempo, czas albo długości toru. |
| **Polimorfizm** | `Exercise.goal`, `measure`, `countdown`, `pace` używane w [exercise_page.dart](lib/ui/widgets/exercise_page.dart) i [set_form.dart](lib/ui/widgets/set_form.dart) | Strona ćwiczenia działa na typie `Exercise`. Sama dobiera pola formularza i tarczę odliczania, bez sprawdzania klasy, więc nowy rodzaj ćwiczenia nie wymaga zmian w ekranach. |
| **Kompozycja** | `TrainingPlan` → `Workout` → `WorkoutStep` → `Exercise` ([workout.dart](lib/domain/workout.dart)), `CountdownController` → `Countdown` ([countdown_controller.dart](lib/ui/countdown_controller.dart)) | Plan składa się z treningów, a trening z ćwiczeń, tak jak w prawdziwym planie. Kontroler zawiera odliczanie, zamiast po nim dziedziczyć, dzięki czemu logika czasu nie zależy od Fluttera. |
| **Obsługa błędów** | `AppException` i trzy klasy pochodne ([errors.dart](lib/domain/errors.dart)) | Każdy błąd ma komunikat dla użytkownika. Formularz pokazuje go przy polach, a [async_content.dart](lib/ui/widgets/async_content.dart) z przyciskiem ponowienia. Nieudany zapis nie powoduje utraty wyników. |

## Rejestr użycia LLM

Kod wersji v0.1.0 wygenerował Claude na podstawie wymagań i planów treningowych
autora. Wpisy podają, jak sprawdzono działanie. Własne zmiany i przegląd kodu
autor dopisuje na bieżąco.

| Plik / fragment | Narzędzie | Do czego użyto i jak zweryfikowano |
|---|---|---|
| `lib/domain/` | Claude | Kod wygenerowany w całości, użyty bez zmian. Sprawdzony testami jednostkowymi z `test/domain/`, w tym przypadkami brzegowymi i błędnymi danymi. |
| `lib/data/` | Claude | Kod wygenerowany w całości, użyty bez zmian. Sprawdzony testami z `test/data/`, w tym na uszkodzonych plikach. |
| `lib/ui/`, `lib/main.dart` | Claude | Kod wygenerowany w całości, użyty bez zmian. Sprawdzony testami z `test/ui/` i przejściem treningu w uruchomionej aplikacji. Autor sprawdził ręcznie paczkę v0.0.1 na Windows: odliczanie, zapis serii, przerwę i historię po ponownym uruchomieniu. |
| `assets/plans/*.json` | Claude | Przepisanie treningów z PDF-ów autora. Serie, powtórzenia, tempo, RIR i przerwy porównane z oryginałem. |
| `test/` | Claude | Testy wygenerowane w całości. |
| `.github/workflows/` | Claude | Konfiguracja wygenerowana w całości. Składnia sprawdzona programem actionlint. |
| `android/`, `ios/`, `windows/` | Claude | Szkielet z polecenia `flutter create`. Zmienione: nazwa aplikacji i rozmiar okna. |
| `README.md`, `docs/` | Claude | Tekst wygenerowany na podstawie wymagań autora i kodu. |
