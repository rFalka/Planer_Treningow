import '../../domain/language.dart';
import '../../domain/recording/activity.dart';
import '../../domain/recording/recording_analysis.dart';
import '../widgets/explanations_card.dart';

/// Objaśnienia wskaźników pracy, które są w tym pliku.
List<Explanation> recordingExplanations(RecordingAnalysis analysis) => [
  if (analysis.efficiency case final efficiency?) ...[
    (
      tr('Na uderzenie serca', 'Per heartbeat'),
      tr(
        'Droga, energia albo wysokość na jedno uderzenie w odcinkach wysiłku. '
            'Im więcej, tym wydajniej, ale porównuj tylko podobne treningi: '
            'przy większym wysiłku ta liczba rośnie sama.',
        'Distance, energy or height per beat in the work. More is more '
            'efficient, but compare only similar workouts: the number rises '
            'by itself with a harder effort.',
      ),
    ),
    if (efficiency.change != null)
      (
        tr('Zmiana w trakcie', 'Change during the workout'),
        tr(
          'W ciągłym wysiłku od 20 min to druga połowa do pierwszej, licząc od '
              '10. minuty. W interwałach podobnej długości to ostatni do '
              'drugiego. Skala 5 i 10% pochodzi od Joe Friela i dotyczy '
              'równego wysiłku; upał i odwodnienie też pogarszają wynik.',
          'In continuous work of 20 min or more it is the second half against '
              'the first, from minute 10. In intervals of similar length it is '
              'the last against the second. The 5 and 10% scale comes from Joe '
              'Friel and applies to steady work; heat and dehydration make it '
              'worse too.',
        ),
      ),
  ],
  if (analysis.power?.normalized != null)
    (
      tr('Moc znormalizowana', 'Normalized power'),
      tr(
        'Sposób Coggana: średnia z 30 s podniesiona do czwartej potęgi, więc '
            'mocne odcinki ważą dużo więcej. Sensowna od ok. 20 min.',
        'Coggan’s method: a 30 s average raised to the fourth power, so hard '
            'parts weigh much more. Useful from about 20 min.',
      ),
    ),
  if (analysis.elevation?.flatSpeedIn(analysis.recording.whole) != null)
    (
      tr('Tempo po płaskim', 'Flat pace'),
      tr(
        'Tempo, które na płaskim kosztowałoby tyle samo energii. Koszt biegu '
            'pod górę i z góry pochodzi z badań Minettiego na bieżni.',
        'The pace that would cost the same energy on flat ground. The cost of '
            'running uphill and downhill comes from Minetti’s treadmill '
            'studies.',
      ),
    ),
  if (analysis.recording.activity == Activity.stairs)
    (
      tr('Kroki na schodach', 'Steps on the stairs'),
      tr(
        'Zegarek liczy kroki po wstrząsach i czasem bierze jeden za dwa. Gdy '
            'odczyty skaczą albo tętno jest za niskie na takie tempo, '
            'aplikacja dzieli je na pół. Bardzo wolnych kroków zegarek nie '
            'widzi wcale.',
        'The watch counts steps from the shocks and sometimes takes one for '
            'two. When the readings jump or the heart rate is too low for '
            'such a pace, the app halves them. Very slow steps are not seen '
            'at all.',
      ),
    ),
];
