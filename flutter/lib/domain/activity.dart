import '../network/search_text.dart';
import 'dates.dart';

/// Effort values are METs, after the Compendium of Physical Activities
/// (rounded); the figures are estimates.
typedef ActivityLevel = ({String label, double met});

/// One thing the user can log, with its intensities or speeds.
class Activity {
  const Activity(this.id, this.name, this.romanian, this.levels, {this.levelTitle = 'Intensity', this.usual = 0});

  /// Stored with each logged entry, so it must not change.
  final String id;
  final String name;

  /// Extra words the search knows.
  final String romanian;
  final List<ActivityLevel> levels;
  final String levelTitle;

  /// The level picked to begin with.
  final int usual;

  bool matches(String query) {
    final text = SearchText.normalize('$name $romanian');
    return SearchText.tokens(query).every(text.contains);
  }
}

/// Kilocalories burned in [minutes] at [met] by someone weighing [weightKg].
double burnedKcal(double met, double weightKg, int minutes) => met * weightKg * minutes / 60;

/// What the entries burned together, in whole kilocalories.
/// Planned activities burn nothing until they are marked as done.
int burnedTotal(List<ActivityEntry> entries) => entries.fold(0.0, (sum, e) => sum + (e.done ? e.kcal : 0)).round();

/// A logged activity. [activityId] is null for one the user named themselves.
class ActivityEntry {
  const ActivityEntry({
    this.id = 0,
    required this.date,
    required this.activityId,
    required this.name,
    this.level = '',
    required this.minutes,
    required this.kcal,
    this.done = true,
    this.planId,
    this.askAt,
  });

  final int id;
  final LocalDate date;
  final String? activityId;
  final String name;
  final String level;
  final int minutes;
  final double kcal;

  /// False for an activity planned ahead and not yet confirmed.
  final bool done;

  /// The repeating plan it comes from, if any.
  final int? planId;

  /// When to ask whether a planned activity happened.
  final LocalTime? askAt;
}

/// An activity repeated on some weekdays, or every [every] days from [start].
class ActivityPlan {
  const ActivityPlan({
    required this.activityId,
    required this.name,
    this.weekdays = const {},
    this.every = 0,
    required this.start,
    required this.askAt,
  });

  final String? activityId;
  final String name;

  /// 1 is Monday. Used when [every] is zero.
  final Set<int> weekdays;
  final int every;
  final LocalDate start;
  final LocalTime askAt;

  /// The days of the plan from [from] to [to], both included.
  List<LocalDate> dates(LocalDate from, LocalDate to) => [
    for (var day = from.isBefore(start) ? start : from; !day.isAfter(to); day = day.plusDays(1))
      if (every > 0 ? (day.epochDay - start.epochDay) % every == 0 : weekdays.contains(day.weekday)) day,
  ];
}

List<ActivityLevel> _one(double met) => [(label: '', met: met)];

List<ActivityLevel> _effort(double light, double moderate, double hard) => [
  (label: 'Light', met: light),
  (label: 'Moderate', met: moderate),
  (label: 'Hard', met: hard),
];

List<ActivityLevel> _two(double moderate, double hard) => [
  (label: 'Moderate', met: moderate),
  (label: 'Hard', met: hard),
];

Activity _martialArt(String id, String name, String romanian) =>
    Activity(id, name, '$romanian arte martiale martial arts', _effort(4, 5.3, 10.3), usual: 1);

final activityGroups = <(String, List<Activity>)>[
  (
    'Walking and running',
    [
      Activity('walking', 'Walking', 'mers pe jos plimbare', _effort(2.8, 3.5, 4.3), usual: 1),
      Activity(
        'running',
        'Running',
        'alergare jogging',
        [
          (label: '6.5', met: 6),
          (label: '8', met: 8.3),
          (label: '10', met: 9.8),
          (label: '12', met: 11.8),
          (label: '14', met: 12.8),
          (label: '16', met: 14.5),
          (label: '18', met: 16),
          (label: '20', met: 19),
        ],
        levelTitle: 'Speed (km/h)',
        usual: 2,
      ),
      Activity('hiking', 'Hiking', 'drumetie munte', _one(6)),
      Activity('backpacking', 'Backpacking', 'mers cu rucsacul', _one(7)),
      Activity('stairs', 'Stair climbing', 'urcat scari', _one(8)),
    ],
  ),
  (
    'Cycling and cardio',
    [
      Activity('cycling', 'Cycling', 'mers cu bicicleta ciclism', _effort(4, 8, 10), usual: 1),
      Activity('exercise_bike', 'Exercise bike', 'bicicleta stationara', _effort(3.5, 6.8, 8.8), usual: 1),
      Activity('spinning', 'Spin class', 'clasa cycling spinning', _one(8.5)),
      Activity('elliptical', 'Elliptical', 'bicicleta eliptica', _one(5)),
      Activity('stepper', 'Stepper', 'stepper', _one(6)),
      Activity('rowing', 'Rowing', 'vaslit aparat de vaslit canotaj', _two(7, 8.5)),
    ],
  ),
  (
    'Gym',
    [
      Activity('weights', 'Weight training', 'antrenament cu greutati sala forta', _effort(3.5, 5, 6), usual: 1),
      Activity(
        'calisthenics',
        'Calisthenics',
        'flotari tractiuni abdomene jumping jacks',
        _effort(2.8, 3.8, 8),
        usual: 1,
      ),
      Activity('intervals', 'Interval training', 'intervale circuit', _two(6, 8)),
      Activity('hiit', 'HIIT', 'intervale intensitate ridicata', _one(8)),
      Activity('crossfit', 'CrossFit', 'crossfit', _one(8)),
      Activity('home_workout', 'Home workout', 'antrenament acasa', _one(4)),
      Activity('jump_rope', 'Jump rope', 'sarit coarda', _effort(8.8, 11.8, 12.3), usual: 1),
    ],
  ),
  (
    'Martial arts',
    [
      _martialArt('aikido', 'Aikido', 'aikido'),
      _martialArt('karate', 'Karate', 'karate'),
      _martialArt('judo', 'Judo', 'judo'),
      _martialArt('bjj', 'Brazilian jiu-jitsu', 'bjj jiu jitsu'),
      _martialArt('taekwondo', 'Taekwondo', 'taekwondo'),
      _martialArt('kickboxing', 'Kickboxing / Muay Thai', 'kickbox'),
      _martialArt('mma', 'MMA', 'mma'),
      _martialArt('wrestling', 'Wrestling', 'lupte'),
      _martialArt('krav_maga', 'Krav Maga', 'krav maga autoaparare'),
      _martialArt('martial_arts', 'Martial arts', 'practicare'),
      Activity('boxing', 'Boxing', 'box sac de box', [
        (label: 'Punching bag', met: 5.5),
        (label: 'Sparring', met: 7.8),
        (label: 'In the ring', met: 12.8),
      ], levelTitle: 'Kind'),
      Activity('fencing', 'Fencing', 'scrima', _one(6)),
    ],
  ),
  (
    'Team sports',
    [
      Activity('football', 'Football', 'fotbal soccer', _two(7, 10)),
      Activity('basketball', 'Basketball', 'baschet', _two(6.5, 8)),
      Activity('handball', 'Handball', 'handbal', _two(8, 12)),
      Activity('volleyball', 'Volleyball', 'volei', _two(4, 6)),
      Activity('beach_volleyball', 'Beach volleyball', 'volei pe plaja', _one(8)),
      Activity('rugby', 'Rugby', 'rugby', _one(8.3)),
      Activity('frisbee', 'Frisbee', 'frisbee', _one(3)),
    ],
  ),
  (
    'Racket sports',
    [
      Activity('tennis', 'Tennis', 'tenis', _one(7.3)),
      Activity('table_tennis', 'Table tennis', 'ping pong tenis de masa', _one(4)),
      Activity('badminton', 'Badminton', 'badminton', _one(5.5)),
      Activity('padel', 'Padel', 'padel', _one(6)),
      Activity('squash', 'Squash', 'squash', _two(7.3, 12)),
    ],
  ),
  (
    'Dance and fitness',
    [
      Activity('dancing', 'Dancing', 'dans', _one(5)),
      Activity('zumba', 'Zumba', 'zumba', _one(6.5)),
      Activity('aerobics', 'Aerobics', 'aerobic', _effort(5, 6.5, 7.3), usual: 1),
      Activity('pilates', 'Pilates', 'pilates', _one(3)),
      Activity(
        'yoga',
        'Yoga',
        'yoga hatha power respiratie',
        [(label: 'Breathing', met: 2), (label: 'Hatha', met: 2.5), (label: 'Power', met: 4)],
        levelTitle: 'Kind',
        usual: 1,
      ),
      Activity('kangoo', 'Kangoo jumps', 'kangoo', _one(7)),
    ],
  ),
  (
    'Water',
    [
      Activity('swimming', 'Swimming', 'inot', _effort(5.8, 8.3, 9.8), usual: 1),
      Activity('water_gym', 'Water aerobics', 'gimnastica in apa', _one(5.3)),
      Activity('kayak', 'Kayaking', 'caiac canoe', _one(5)),
      Activity('surfing', 'Surfing', 'surf', _one(3)),
      Activity('diving', 'Scuba diving', 'scufundari', _one(7)),
      Activity('snorkeling', 'Snorkeling', 'snorkeling', _one(5)),
    ],
  ),
  (
    'Winter',
    [
      Activity('ski', 'Skiing', 'ski schi', _one(7)),
      Activity('cross_country_ski', 'Cross-country skiing', 'schi fond', _one(9)),
      Activity('snowboard', 'Snowboarding', 'snowboard placa', _one(5.3)),
      Activity('ice_skating', 'Ice skating', 'patinaj', _one(7)),
      Activity('sledding', 'Sledding', 'sanie saniut', _one(7)),
    ],
  ),
  (
    'Outdoor and games',
    [
      Activity('climbing', 'Climbing', 'catarare escalada', _one(8)),
      Activity('rollerblading', 'Rollerblading', 'mers cu role', _one(7.5)),
      Activity('skateboarding', 'Skateboarding', 'skateboard', _one(5)),
      Activity('horse_riding', 'Horse riding', 'calarit echitatie', _one(5.5)),
      Activity('golf', 'Golf', 'golf', _one(4.8)),
      Activity('fishing', 'Fishing', 'pescuit', _one(3.5)),
      Activity('bowling', 'Bowling', 'bowling popice', _one(3)),
      Activity('billiards', 'Billiards', 'biliard', _one(2.5)),
      Activity('darts', 'Darts', 'darts sageti', _one(2.5)),
    ],
  ),
  (
    'Home and daily life',
    [
      Activity('housework', 'Housework', 'activitati casnice treburi', _one(3.3)),
      Activity('cleaning', 'Cleaning', 'curatenie', _effort(2.3, 3.5, 4.5), usual: 1),
      Activity('gardening', 'Gardening', 'gradinarit', _one(3.8)),
      Activity('lawn_mowing', 'Mowing the lawn', 'tuns iarba', _one(5.5)),
      Activity('snow_shoveling', 'Shovelling snow', 'dat zapada', _one(5.3)),
      Activity('moving', 'Moving furniture', 'mutat mobila', _one(5.8)),
      Activity('playing_children', 'Playing with children', 'joaca cu copiii', _one(3.5)),
      Activity('standing', 'Standing', 'stat in picioare', _one(1.8)),
      Activity('driving', 'Driving', 'condus auto masina', _one(2.5)),
      Activity('sex', 'Sex', 'sex', _two(1.8, 2.8)),
    ],
  ),
];

final activities = [for (final (_, group) in activityGroups) ...group];
