import 'dart:math' as math;
import 'dart:typed_data';

import 'package:planer_treningow/domain/heart_rate_zones.dart';
import 'package:planer_treningow/domain/recording/activity.dart';
import 'package:planer_treningow/domain/recording/channel.dart';
import 'package:planer_treningow/domain/recording/recording.dart';
import 'package:planer_treningow/domain/time_range.dart';

import 'heart_rate.dart';

// Treningi do testów analizy plików z zegarka.

/// Odcinek treningu: ile sekund i jak ciężko, od 0 do 1.
typedef Effort = (int seconds, double load);

/// Równe interwały z przerwami, bez przerwy po ostatnim.
List<Effort> intervalsOf(
  int count,
  int seconds, {
  required int rest,
  double load = 0.95,
  double easy = 0.35,
}) => [
  for (var index = 0; index < count; index++) ...[
    if (index > 0) (rest, easy),
    (seconds, load),
  ],
];

/// Trening złożony z [efforts]: prędkość, moc i kadencja idą za wysiłkiem od
/// razu, z drobnymi wahaniami, a tętno dogania go jak u człowieka.
Recording recordingOf(
  List<Effort> efforts, {
  Activity activity = Activity.running,
  Set<Channel> channels = const {Channel.heartRate, Channel.speed},
  DateTime? start,
  HeartRateZones? zones,
}) {
  final random = math.Random(7);
  final loads = [
    for (final (seconds, load) in efforts)
      for (var second = 0; second < seconds; second++) load,
  ];
  List<double> noisy(double top, double noise) => [
    for (final load in loads)
      math.max(0, load * top + (random.nextDouble() - 0.5) * noise),
  ];
  final speed = noisy(4.5, 0.4);
  var meters = 0.0;
  return Recording(
    activity: activity,
    start: start ?? DateTime.utc(2026, 12, 21, 17),
    zones: zones,
    channels: {
      if (channels.contains(Channel.heartRate))
        Channel.heartRate: _heartRateFor(loads),
      if (channels.contains(Channel.speed)) ...{
        Channel.speed: speed,
        Channel.distance: [for (final value in speed) meters += value],
      },
      if (channels.contains(Channel.power)) Channel.power: noisy(300, 80),
      if (channels.contains(Channel.cadence))
        Channel.cadence: noisy(activity.hasSteps ? 180 : 95, 4),
    },
  );
}

/// Interwały po 4 min i przerwy po 3 min z dokładnie taką pracą [work]
/// i tętnem [beats].
Recording evenIntervals({
  required DateTime start,
  required double work,
  required double beats,
  int count = 4,
  Channel channel = Channel.speed,
  Activity activity = Activity.running,
  HeartRateZones? zones,
}) {
  const interval = 240, rest = 180;
  var meters = 0.0;
  final output = [
    for (var index = 0; index < count; index++) ...[
      ...List.filled(interval, work),
      ...List.filled(rest, work / 2),
    ],
  ];
  return Recording(
    activity: activity,
    start: start,
    zones: zones,
    channels: {
      channel: output,
      if (channel == Channel.speed)
        // Droga do początku każdej sekundy.
        Channel.distance: [
          for (final speed in output) (meters += speed) - speed,
        ],
      Channel.heartRate: [
        for (var index = 0; index < count; index++) ...[
          ...averaging(beats, interval),
          ..._recoveringFrom(beats, rest),
        ],
      ],
    },
  );
}

/// Odcinki po 1, 2 i 4 min, coraz wolniej i z coraz wyższym tętnem, z minutą
/// marszu po każdym.
Recording pyramid() {
  const parts = [(60, 5.0, 160.0), (120, 4.0, 170.0), (240, 3.5, 180.0)];
  var meters = 0.0;
  final speed = [
    for (final (seconds, speed, _) in parts) ...[
      ...List.filled(seconds, speed),
      ...List.filled(60, 1.0),
    ],
  ];
  return Recording(
    activity: Activity.running,
    start: DateTime.utc(2026, 12, 21, 17),
    channels: {
      Channel.speed: speed,
      // Droga do początku każdej sekundy.
      Channel.distance: [for (final value in speed) (meters += value) - value],
      Channel.heartRate: [
        for (final (seconds, _, beats) in parts) ...[
          ...List.filled(seconds, beats),
          ...List.filled(60, 130.0),
        ],
      ],
    },
  );
}

/// Odcinki wysiłku z [pyramid].
final pyramidWork = [rangeOf(0, 60), rangeOf(120, 240), rangeOf(300, 540)];

/// Odcinki wysiłku z [evenIntervals].
List<TimeRange> evenWork({int count = 4}) => [
  for (var index = 0; index < count; index++)
    rangeOf(index * 420, index * 420 + 240),
];

/// Całkowite uderzenia, których średnia to [beats], np. 170 i 171 na zmianę.
List<double> averaging(double beats, int seconds) => [
  for (var second = 0; second < seconds; second++)
    beats.floorToDouble() +
        (second % 10 < ((beats - beats.floor()) * 10).round() ? 1 : 0),
];

/// Przerwa, w której tętno w 10 s spada o 40, a przed kolejnym wysiłkiem tak
/// samo wraca. Skok od razu wyglądałby na błąd czujnika.
List<double> _recoveringFrom(double beats, int seconds) => [
  for (final (second, value) in averaging(beats - 40, seconds).indexed)
    value + math.max(0, 40 - 4 * math.min(second + 1, seconds - second)),
];

/// Bieg po dwóch kilometrowych okrążeniach z jednym pagórkiem na każdym,
/// z trasą, wysokością i kadencją, która pod koniec spada.
Recording hillyRun({int seconds = 2100, HeartRateZones? zones}) {
  final run = recordingOf(
    [(seconds, 0.7)],
    channels: const {Channel.heartRate, Channel.speed},
    zones: zones,
  );
  // Koło o obwodzie 2 km pod Krakowem.
  const radius = 2000 / (2 * math.pi) / 111320;
  double angleAt(double meters) => meters / 2000 * 2 * math.pi;
  final meters = run.valuesOf(Channel.distance);
  return run
      .withChannel(Channel.altitude, [
        for (final value in meters) 220 - 15 * math.cos(angleAt(value)),
      ])
      .withChannel(Channel.latitude, [
        for (final value in meters) 50.05 + radius * math.sin(angleAt(value)),
      ])
      .withChannel(Channel.longitude, [
        for (final value in meters)
          19.9 +
              radius *
                  math.cos(angleAt(value)) /
                  math.cos(50.05 * math.pi / 180),
      ])
      .withChannel(Channel.cadence, [
        for (var second = 0; second < seconds; second++)
          second * 4 < seconds * 3 ? 176 : 168,
      ]);
}

/// Wędrówka z kolejnych odcinków: ile sekund, metrów w górę, prędkość w m/s
/// i tętno. Odcinek bez tętna to pauza zegarka.
Recording hikeOf(
  List<(int seconds, double climb, double speed, double? beats)> parts, {
  Activity activity = Activity.hiking,
}) {
  var height = 900.0, meters = 0.0;
  final channels = <Channel, List<double>>{
    for (final channel in const [
      Channel.altitude,
      Channel.distance,
      Channel.speed,
      Channel.heartRate,
    ])
      channel: [],
  };
  for (final (seconds, climb, speed, beats) in parts) {
    for (var second = 0; second < seconds; second++) {
      height += climb / seconds;
      meters += speed;
      final isPaused = beats == null;
      channels[Channel.altitude]!.add(isPaused ? Recording.missing : height);
      channels[Channel.distance]!.add(isPaused ? Recording.missing : meters);
      channels[Channel.speed]!.add(isPaused ? Recording.missing : speed);
      channels[Channel.heartRate]!.add(beats ?? Recording.missing);
    }
  }
  return Recording(
    activity: activity,
    start: DateTime.utc(2026, 8, 15, 6),
    channels: channels,
  );
}

/// Tętno, które zbliża się do poziomu wysiłku: szybciej w górę niż w dół.
List<double> _heartRateFor(List<double> loads) {
  var beats = 95.0;
  return [
    for (final load in loads)
      () {
        final goal = 95 + 95 * load;
        beats += (goal - beats) / (goal > beats ? 45 : 60);
        return beats.roundToDouble();
      }(),
  ];
}

/// Fragment od [from] do [to] sekundy.
TimeRange rangeOf(int from, int to) =>
    (from: Duration(seconds: from), to: Duration(seconds: to));

/// Odcinki jako pary sekund, żeby czytelnie porównać je z planem.
List<(int, int)> secondsOf(Iterable<TimeRange> ranges) => [
  for (final (:from, :to) in ranges) (from.inSeconds, to.inSeconds),
];

/// Zapisuje [recording] jako plik .fit, tak jak zrobiłby to zegarek.
Uint8List fitFileOf(Recording recording) => fitFileWith([recording]);

/// Plik z kilkoma treningami, jeden po drugim.
Uint8List fitFileWith(List<Recording> recordings) {
  final file = FitFile()
    ..define(
      0,
      fields: const [
        (253, 4),
        (3, 1),
        (6, 2),
        (5, 4),
        (7, 2),
        (4, 1),
        (2, 2),
        (108, 2),
        (136, 1),
        (0, 4),
        (1, 4),
      ],
      types: const {0: FitFile.signed32, 1: FitFile.signed32},
    )
    ..define(
      1,
      message: 18,
      fields: const [(253, 4), (2, 4), (7, 4), (5, 1), (6, 1)],
    )
    ..define(
      2,
      message: 216,
      fields: const [(253, 4), (6, 6), (11, 1), (10, 1), (13, 1)],
      types: const {6: 0x02},
    );
  for (final recording in recordings) {
    final start = FitFile.secondsOf(recording.start);
    for (var second = 0; second < recording.seconds; second++) {
      int field(Channel channel, num Function(double value) scaled, int none) {
        final value = recording.valueAt(channel, Duration(seconds: second));
        return value == null ? none : scaled(value).round();
      }

      int angle(Channel channel) =>
          field(channel, (value) => value / 180 * 0x80000000, 0x7FFFFFFF);

      file.add(0, [
        (start + second, 4),
        (field(Channel.heartRate, (value) => value, 0xFF), 1),
        (field(Channel.speed, (value) => value * 1000, 0xFFFF), 2),
        (field(Channel.distance, (value) => value * 100, 0xFFFFFFFF), 4),
        (field(Channel.power, (value) => value, 0xFFFF), 2),
        (
          field(
            Channel.cadence,
            (value) => recording.activity.hasSteps ? value / 2 : value,
            0xFF,
          ),
          1,
        ),
        (field(Channel.altitude, (value) => (value + 500) * 5, 0xFFFF), 2),
        (field(Channel.breathing, (value) => value * 100, 0xFFFF), 2),
        (field(Channel.wristHeartRate, (value) => value, 0xFF), 1),
        (angle(Channel.latitude), 4),
        (angle(Channel.longitude), 4),
      ]);
    }
    final (sport, subSport) = switch (recording.activity) {
      Activity.running => (1, 0),
      Activity.treadmill => (1, 1),
      Activity.cycling => (2, 0),
      Activity.swimming => (5, 0),
      Activity.rowing => (4, 14),
      Activity.stairs => (4, 16),
      Activity.walking => (11, 0),
      Activity.hiking => (17, 0),
      Activity.skiing => (13, 0),
      _ => (0, 0),
    };
    file.add(1, [
      (start + recording.seconds, 4),
      (start, 4),
      (recording.seconds * 1000, 4),
      (sport, 1),
      (subSport, 1),
    ]);
    if (recording.zones case final zones?) {
      file.addBytes(2, [
        ..._bytesOf(start, 4),
        ...zones.starts,
        zones.max,
        zones.max,
        // Procent progu mleczanowego albo tętna maksymalnego.
        zones.threshold == null ? 1 : 3,
        zones.threshold ?? 0,
      ]);
    }
  }
  return file.build();
}

List<int> _bytesOf(int value, int size) => [
  for (var index = 0; index < size; index++) (value >> 8 * index) & 0xFF,
];
