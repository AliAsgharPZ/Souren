class ArioDayRecord {
  int lessons;
  int answers;
  int correctAnswers;
  int topicAnswers;
  int battleAttempts;
  int battleBest;

  ArioDayRecord({
    this.lessons = 0,
    this.answers = 0,
    this.correctAnswers = 0,
    this.topicAnswers = 0,
    this.battleAttempts = 0,
    this.battleBest = 0,
  });

  factory ArioDayRecord.fromJson(Map<String, dynamic> json) => ArioDayRecord(
        lessons: _readInt(json['lessons']),
        answers: _readInt(json['answers']),
        correctAnswers: _readInt(json['correctAnswers']),
        topicAnswers: _readInt(json['topicAnswers']),
        battleAttempts: _readInt(json['battleAttempts']) +
            _readInt(json['bossAttempts']) + _readInt(json['ghostAttempts']),
        battleBest: [
          _readInt(json['battleBest']),
          _readInt(json['dailyBossBest']),
          _readInt(json['ghostBest']),
        ].reduce((a, b) => a > b ? a : b),
      );

  int get bossAttempts => battleAttempts;
  int get dailyBossBest => battleBest;
  int get ghostAttempts => 0;
  int get ghostBest => 0;

  Map<String, dynamic> toJson() => {
        'lessons': lessons,
        'answers': answers,
        'correctAnswers': correctAnswers,
        'topicAnswers': topicAnswers,
        'battleAttempts': battleAttempts,
        'battleBest': battleBest,
      };
}

int _readInt(Object? value) => value is num ? value.toInt() : 0;

String arioDateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

DateTime _dayAsUtc(String key) => DateTime.parse('${key}T00:00:00Z');

class ArioDailyMission {
  final String id;
  final String title;
  final String description;
  final int progress;
  final int target;

  const ArioDailyMission({
    required this.id,
    required this.title,
    required this.description,
    required this.progress,
    required this.target,
  });

  bool get complete => progress >= target;
  double get fraction => target <= 0 ? 1 : (progress / target).clamp(0.0, 1.0).toDouble();
}

class ArioPeriodSummary {
  final int activeDays;
  final int lessons;
  final int answers;
  final int correctAnswers;
  final int topicAnswers;
  final int battleAttempts;
  final int bestBattleScore;

  const ArioPeriodSummary({
    required this.activeDays,
    required this.lessons,
    required this.answers,
    required this.correctAnswers,
    required this.topicAnswers,
    required this.battleAttempts,
    required this.bestBattleScore,
  });

  double get accuracy => answers == 0 ? 0 : correctAnswers / answers;
  int get bossAttempts => battleAttempts;
}

class ArioOfflineEvent {
  final String id;
  final String title;
  final String description;
  final String metricLabel;
  final int target;
  final int progress;

  const ArioOfflineEvent({
    required this.id,
    required this.title,
    required this.description,
    required this.metricLabel,
    required this.target,
    required this.progress,
  });

  bool get complete => progress >= target;
  double get fraction => target <= 0 ? 1 : (progress / target).clamp(0.0, 1.0).toDouble();
}

class ArioAchievement {
  final String id;
  final String title;
  final String description;

  const ArioAchievement({
    required this.id,
    required this.title,
    required this.description,
  });
}

class ArioGamificationState {
  static const achievements = <ArioAchievement>[
    ArioAchievement(id: 'first-lesson', title: 'آغازگر', description: 'اولین درس را کامل کن.'),
    ArioAchievement(id: 'ten-lessons', title: 'پیگیر یادگیری', description: '۱۰ درس را به پایان برسان.'),
    ArioAchievement(id: 'fifty-words', title: 'واژه‌شناس', description: '۵۰ واژه را یاد بگیر.'),
    ArioAchievement(id: 'fifty-answers', title: 'دست‌گرم', description: 'به ۵۰ تمرین پاسخ بده.'),
    ArioAchievement(id: 'three-day-streak', title: 'سه روز پیوسته', description: 'سه روز پیاپی فعالیت آموزشی داشته باش.'),
    ArioAchievement(id: 'seven-day-streak', title: 'هفتهٔ منظم', description: 'هفت روز پیاپی فعالیت آموزشی داشته باش.'),
    ArioAchievement(id: 'ghost-battle-ten', title: 'قهرمان نبرد شبح', description: 'در نبرد شبح به رکورد ۱۰ برس.'),
    ArioAchievement(id: 'topic-fifteen', title: 'کاوشگر موضوعی', description: '۱۵ تمرین از گروه‌های موضوعی انجام بده.'),
  ];

  static const avatarIds = <String>['reader', 'explorer', 'scholar', 'writer', 'thinker', 'special'];
  static const maxLives = 5;
  static const maxEnergy = 5;
  static const energyInterval = Duration(hours: 1);

  static const _eventDefinitions = <({
    String id,
    String title,
    String description,
    String metric,
    int target,
  })>[
    (id: 'precision', title: 'هفتهٔ دقت', description: 'در طول هفته ۱۵ پاسخ درست ثبت کن.', metric: 'correctAnswers', target: 15),
    (id: 'consistency', title: 'هفتهٔ پیوستگی', description: 'در چهار روز متفاوت فعالیت آموزشی داشته باش.', metric: 'activeDays', target: 4),
    (id: 'milestones', title: 'هفتهٔ مرحله‌ها', description: 'سه درس را در همین هفته کامل کن.', metric: 'lessons', target: 3),
    (id: 'exploration', title: 'هفتهٔ کاوش', description: '۱۵ تمرین از گروه‌های موضوعی انجام بده.', metric: 'topicAnswers', target: 15),
  ];

  String? lastActiveDay;
  int currentStreak;
  int bestStreak;
  int points;
  int coins;
  int lives;
  int energy;
  int correctStreak;
  int streakKeepers;
  int energyUpdatedAt;
  int doublePointsUntil;
  String profileFrame;
  String profileBackground;
  String colorTheme;
  final Set<String> ownedShopItems;
  int bestBattleScore;
  List<int> battleBestTrack;
  String avatarId;
  int avatarTone;
  final Map<String, ArioDayRecord> history;
  final Set<String> unlockedAchievements;

  ArioGamificationState({
    this.lastActiveDay,
    this.currentStreak = 0,
    this.bestStreak = 0,
    this.points = 0,
    this.coins = 0,
    this.lives = maxLives,
    this.energy = maxEnergy,
    this.correctStreak = 0,
    this.streakKeepers = 0,
    int? energyUpdatedAt,
    this.doublePointsUntil = 0,
    this.profileFrame = 'none',
    this.profileBackground = 'none',
    this.colorTheme = 'default',
    Set<String>? ownedShopItems,
    this.bestBattleScore = 0,
    List<int>? battleBestTrack,
    this.avatarId = 'reader',
    this.avatarTone = 0,
    Map<String, ArioDayRecord>? history,
    Set<String>? unlockedAchievements,
  })  : energyUpdatedAt = energyUpdatedAt ?? DateTime.now().millisecondsSinceEpoch,
        ownedShopItems = ownedShopItems ?? <String>{},
        battleBestTrack = battleBestTrack ?? <int>[],
        history = history ?? <String, ArioDayRecord>{},
        unlockedAchievements = unlockedAchievements ?? <String>{};

  factory ArioGamificationState.fromJson(Object? value) {
    if (value is! Map) return ArioGamificationState();
    final json = Map<String, dynamic>.from(value);
    final rawHistory = json['history'];
    final history = <String, ArioDayRecord>{};
    if (rawHistory is Map) {
      for (final entry in rawHistory.entries) {
        if (entry.value is Map) {
          history[entry.key.toString()] = ArioDayRecord.fromJson(
            Map<String, dynamic>.from(entry.value as Map),
          );
        }
      }
    }
    final rawTrack = json['battleBestTrack'] ?? json['ghostBestTrack'];
    final track = rawTrack is List
        ? rawTrack.whereType<num>().map((item) => item.toInt()).toList()
        : <int>[];
    final legacyBest = [
      _readInt(json['bestBattleScore']),
      _readInt(json['bestDailyBossScore']),
      _readInt(json['bestGhostScore']),
    ].reduce((a, b) => a > b ? a : b);
    final battleTrack = track;
    final rawUnlocked = json['unlockedAchievements'];
    final unlocked = rawUnlocked is List
        ? rawUnlocked.map((item) => item.toString()).toSet()
        : <String>{};
    final hadLegacyBossAchievement = unlocked.remove('daily-boss-ten');
    final hadLegacyGhostAchievement = unlocked.remove('ghost-ten');
    if (hadLegacyBossAchievement || hadLegacyGhostAchievement) {
      unlocked.add('ghost-battle-ten');
    }
    final avatar = json['avatarId']?.toString() ?? 'reader';
    return ArioGamificationState(
      lastActiveDay: json['lastActiveDay']?.toString(),
      currentStreak: _readInt(json['currentStreak']),
      bestStreak: _readInt(json['bestStreak']),
      points: _readInt(json['points']),
      coins: _readInt(json['coins']),
      lives: (json.containsKey('lives') ? _readInt(json['lives']) : maxLives).clamp(0, maxLives).toInt(),
      energy: (json.containsKey('energy') ? _readInt(json['energy']) : maxEnergy).clamp(0, maxEnergy).toInt(),
      correctStreak: _readInt(json['correctStreak']),
      streakKeepers: _readInt(json['streakKeepers']),
      energyUpdatedAt: _readInt(json['energyUpdatedAt']) == 0 ? DateTime.now().millisecondsSinceEpoch : _readInt(json['energyUpdatedAt']),
      doublePointsUntil: _readInt(json['doublePointsUntil']),
      profileFrame: json['profileFrame']?.toString() ?? 'none',
      profileBackground: json['profileBackground']?.toString() ?? 'none',
      colorTheme: json['colorTheme']?.toString() ?? 'default',
      ownedShopItems: (json['ownedShopItems'] as List?)?.map((e) => e.toString()).toSet() ?? <String>{},
      bestBattleScore: legacyBest,
      battleBestTrack: battleTrack,
      avatarId: avatarIds.contains(avatar) ? avatar : 'reader',
      avatarTone: _readInt(json['avatarTone']).clamp(0, 3).toInt(),
      history: history,
      unlockedAchievements: unlocked,
    );
  }

  Map<String, dynamic> toJson() => {
        'lastActiveDay': lastActiveDay,
        'currentStreak': currentStreak,
        'bestStreak': bestStreak,
        'points': points,
        'coins': coins,
        'lives': lives,
        'energy': energy,
        'correctStreak': correctStreak,
        'streakKeepers': streakKeepers,
        'energyUpdatedAt': energyUpdatedAt,
        'doublePointsUntil': doublePointsUntil,
        'profileFrame': profileFrame,
        'profileBackground': profileBackground,
        'colorTheme': colorTheme,
        'ownedShopItems': ownedShopItems.toList()..sort(),
        'bestBattleScore': bestBattleScore,
        'battleBestTrack': battleBestTrack,
        'avatarId': avatarId,
        'avatarTone': avatarTone,
        'history': {
          for (final key in (history.keys.toList()..sort()))
            key: history[key]!.toJson(),
        },
        'unlockedAchievements': unlockedAchievements.toList()..sort(),
      };

  ArioDayRecord recordFor(DateTime date) =>
      history[arioDateKey(date)] ?? ArioDayRecord();

  ArioDayRecord _mutableRecord(DateTime date) =>
      history.putIfAbsent(arioDateKey(date), ArioDayRecord.new);

  int streakOn(DateTime date) {
    final last = lastActiveDay;
    if (last == null) return 0;
    final gap = _dayAsUtc(arioDateKey(date)).difference(_dayAsUtc(last)).inDays;
    return gap >= 0 && gap <= 1 ? currentStreak : 0;
  }

  void _markActive(DateTime date) {
    final key = arioDateKey(date);
    if (lastActiveDay == key) return;
    final previous = lastActiveDay;
    if (previous == null) {
      currentStreak = 1;
    } else {
      final gap = _dayAsUtc(key).difference(_dayAsUtc(previous)).inDays;
      if (gap == 1) {
        currentStreak++;
      } else if (gap == 2 && streakKeepers > 0) {
        streakKeepers--;
        currentStreak++;
      } else {
        currentStreak = 1;
      }
    }
    coins += 2;
    lastActiveDay = key;
    if (currentStreak > bestStreak) bestStreak = currentStreak;
  }

  void recordActivity(
    DateTime date, {
    int lessons = 0,
    int answers = 0,
    int correctAnswers = 0,
    int topicAnswers = 0,
  }) {
    if (lessons <= 0 && answers <= 0 && correctAnswers <= 0 && topicAnswers <= 0) return;
    _markActive(date);
    final day = _mutableRecord(date);
    day.lessons += lessons < 0 ? 0 : lessons;
    day.answers += answers < 0 ? 0 : answers;
    day.correctAnswers += correctAnswers < 0 ? 0 : correctAnswers;
    day.topicAnswers += topicAnswers < 0 ? 0 : topicAnswers;
    _trimHistory(date);
  }

  void recordGhostBattle(DateTime date, List<int> scoreTrack) {
    _markActive(date);
    final day = _mutableRecord(date);
    day.battleAttempts++;
    final score = scoreTrack.isEmpty ? 0 : scoreTrack.last;
    if (score > day.battleBest) day.battleBest = score;
    if (score > bestBattleScore) bestBattleScore = score;
    final previousTrackBest = battleBestTrack.isEmpty ? 0 : battleBestTrack.last;
    if (score > previousTrackBest) {
      battleBestTrack = List<int>.unmodifiable(scoreTrack);
    }
    awardPoints(20);
    coins += 10;
    _trimHistory(date);
    refreshAchievements(knownWords: 0);
  }

  // Compatibility accessors for the isolated v0.4.7.9 Souren shell.
  int get bestDailyBossScore => bestBattleScore;
  int get bestGhostScore => bestBattleScore;
  List<int> get ghostBestTrack => battleBestTrack;

  void recordDailyBoss(DateTime date, int score) =>
      recordGhostBattle(date, <int>[score]);

  void recordGhostRun(DateTime date, List<int> scoreTrack) =>
      recordGhostBattle(date, scoreTrack);

  bool get doublePointsActive => doublePointsUntil > DateTime.now().millisecondsSinceEpoch;

  void awardPoints(int amount) {
    if (amount <= 0) return;
    points += doublePointsActive ? amount * 2 : amount;
  }

  void awardLesson({required bool noMistakes}) {
    awardPoints(10);
    coins += 5;
    if (noMistakes) coins += 5;
  }

  void awardReview() {
    awardPoints(5);
    coins += 2;
  }

  void refreshEnergy([DateTime? at]) {
    final now = at ?? DateTime.now();
    if (energy >= maxEnergy) {
      energy = maxEnergy;
      energyUpdatedAt = now.millisecondsSinceEpoch;
      return;
    }
    final previous = DateTime.fromMillisecondsSinceEpoch(energyUpdatedAt);
    final elapsed = now.difference(previous).inSeconds;
    if (elapsed < energyInterval.inSeconds) return;
    final restored = (elapsed ~/ energyInterval.inSeconds).clamp(0, maxEnergy - energy).toInt();
    if (restored <= 0) return;
    energy += restored;
    energyUpdatedAt = energy >= maxEnergy
        ? now.millisecondsSinceEpoch
        : previous.add(Duration(seconds: restored * energyInterval.inSeconds)).millisecondsSinceEpoch;
  }

  bool spendEnergy([DateTime? at]) {
    refreshEnergy(at);
    if (energy <= 0) return false;
    energy--;
    if (energy == maxEnergy - 1) energyUpdatedAt = (at ?? DateTime.now()).millisecondsSinceEpoch;
    return true;
  }

  bool spendLife() {
    if (lives <= 0) return false;
    lives--;
    return true;
  }

  ({bool life, bool energy}) recordAnswer(bool correct, [DateTime? at]) {
    if (!correct) {
      correctStreak = 0;
      spendLife();
      return (life: false, energy: false);
    }
    correctStreak++;
    var gainedLife = false;
    var gainedEnergy = false;
    if (correctStreak % 5 == 0 && lives < maxLives) {
      lives++;
      gainedLife = true;
    }
    if (correctStreak % 10 == 0) {
      refreshEnergy(at);
      if (energy < maxEnergy) {
        energy++;
        gainedEnergy = true;
      }
    }
    return (life: gainedLife, energy: gainedEnergy);
  }

  void _trimHistory(DateTime date) {
    if (history.length <= 420) return;
    final cutoff = DateTime.utc(date.year, date.month, date.day).subtract(const Duration(days: 420));
    history.removeWhere((key, _) {
      try {
        return _dayAsUtc(key).isBefore(cutoff);
      } catch (_) {
        return true;
      }
    });
  }

  ArioDayRecord dailyRecord([DateTime? date]) => recordFor(date ?? DateTime.now());

  List<ArioDailyMission> dailyMissions([DateTime? date]) {
    final day = dailyRecord(date);
    return [
      ArioDailyMission(
        id: 'lesson',
        title: 'یک درس کامل کن',
        description: 'یک مرحله از مسیر یادگیری را به پایان برسان.',
        progress: day.lessons.clamp(0, 1).toInt(),
        target: 1,
      ),
      ArioDailyMission(
        id: 'practice',
        title: 'پنج تمرین انجام بده',
        description: 'به پنج پرسش آموزشی پاسخ بده.',
        progress: day.answers.clamp(0, 5).toInt(),
        target: 5,
      ),
      ArioDailyMission(
        id: 'ghost-battle',
        title: 'یک نبرد شبح را کامل کن',
        description: 'در ۳۰ ثانیه با بهترین اجرای قبلی خودت رقابت کن.',
        progress: day.battleAttempts.clamp(0, 1).toInt(),
        target: 1,
      ),
    ];
  }

  int completedDailyMissionsFor([DateTime? date]) => dailyMissions(date).where((mission) => mission.complete).length;

  int get completedDailyMissions => completedDailyMissionsFor();

  ArioPeriodSummary summary(DateTime start, DateTime end) {
    var activeDays = 0;
    var lessons = 0;
    var answers = 0;
    var correct = 0;
    var topicAnswers = 0;
    var battleAttempts = 0;
    var bestBattle = 0;
    final first = DateTime.utc(start.year, start.month, start.day);
    final last = DateTime.utc(end.year, end.month, end.day);
    for (final entry in history.entries) {
      DateTime day;
      try {
        day = _dayAsUtc(entry.key);
      } catch (_) {
        continue;
      }
      if (day.isBefore(first) || day.isAfter(last)) continue;
      final value = entry.value;
      if (value.lessons + value.answers + value.battleAttempts > 0) activeDays++;
      lessons += value.lessons;
      answers += value.answers;
      correct += value.correctAnswers;
      topicAnswers += value.topicAnswers;
      battleAttempts += value.battleAttempts;
      if (value.battleBest > bestBattle) bestBattle = value.battleBest;
    }
    return ArioPeriodSummary(
      activeDays: activeDays,
      lessons: lessons,
      answers: answers,
      correctAnswers: correct,
      topicAnswers: topicAnswers,
      battleAttempts: battleAttempts,
      bestBattleScore: bestBattle,
    );
  }

  ArioPeriodSummary weeklySummary([DateTime? date]) {
    final now = date ?? DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    final start = day.subtract(Duration(days: day.weekday - DateTime.monday));
    return summary(start, start.add(const Duration(days: 6)));
  }

  ArioPeriodSummary monthlySummary([DateTime? date]) {
    final now = date ?? DateTime.now();
    final start = DateTime(now.year, now.month, 1);
    final end = DateTime(now.year, now.month + 1, 0);
    return summary(start, end);
  }

  ArioOfflineEvent offlineEvent([DateTime? date]) {
    final now = date ?? DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    final weekStart = day.subtract(Duration(days: day.weekday - DateTime.monday));
    final week = weeklySummary(now);
    final weekIndex = weekStart.difference(DateTime(now.year, 1, 1)).inDays ~/ 7;
    final definition = _eventDefinitions[weekIndex.abs() % _eventDefinitions.length];
    final progress = switch (definition.metric) {
      'correctAnswers' => week.correctAnswers,
      'activeDays' => week.activeDays,
      'lessons' => week.lessons,
      'topicAnswers' => week.topicAnswers,
      _ => 0,
    };
    return ArioOfflineEvent(
      id: definition.id,
      title: definition.title,
      description: definition.description,
      metricLabel: definition.metric == 'activeDays'
          ? 'روز فعال'
          : definition.metric == 'lessons'
              ? 'درس'
              : definition.metric == 'topicAnswers'
                  ? 'تمرین موضوعی'
                  : 'پاسخ درست',
      target: definition.target,
      progress: progress,
    );
  }

  void refreshAchievements({
    required int knownWords,
    int? completedLessons,
  }) {
    final lessons = completedLessons ?? history.values.fold<int>(0, (sum, item) => sum + item.lessons);
    final answers = history.values.fold<int>(0, (sum, item) => sum + item.answers);
    final topicAnswers = history.values.fold<int>(0, (sum, item) => sum + item.topicAnswers);
    final unlocked = <String>{
      if (lessons >= 1) 'first-lesson',
      if (lessons >= 10) 'ten-lessons',
      if (knownWords >= 50) 'fifty-words',
      if (answers >= 50) 'fifty-answers',
      if (bestStreak >= 3) 'three-day-streak',
      if (bestStreak >= 7) 'seven-day-streak',
      if (bestBattleScore >= 10) 'ghost-battle-ten',
      if (topicAnswers >= 15) 'topic-fifteen',
    };
    unlockedAchievements.addAll(unlocked);
  }

  void setAvatar(String id, int tone) {
    avatarId = avatarIds.contains(id) ? id : 'reader';
    avatarTone = tone.clamp(0, 3).toInt();
  }
}
