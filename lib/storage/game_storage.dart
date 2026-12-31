import '../model/play_streak.dart';
import 'package:get_storage/get_storage.dart';

import '../model/daily_reward.dart';

class GameStorage {
  static final GetStorage _storage = GetStorage();

  static String _progressKey(String mode) => 'arrow_game_progress_$mode';

  // ---------------------------------------------------------------------------
  // Load progress
  // ---------------------------------------------------------------------------

  static Map<String, dynamic>? loadProgress(String mode) {
    final data = _storage.read(_progressKey(mode));

    if (data == null || data is! Map) {
      return null;
    }

    return Map<String, dynamic>.from(data);
  }

  // ---------------------------------------------------------------------------
  // Level stars — saved independently for each game mode
  // ---------------------------------------------------------------------------

  /// Returns the saved star ratings for all levels in a mode.
  /// Keys are level numbers stored as strings.
  static Map<String, int> loadLevelStars(String mode) {
    final rawStars = loadProgress(mode)?['levelStars'];

    if (rawStars is! Map) {
      return <String, int>{};
    }

    final result = <String, int>{};

    for (final entry in rawStars.entries) {
      final value = entry.value;

      if (value is num) {
        result[entry.key.toString()] = value.toInt().clamp(0, 5).toInt();
      }
    }

    return result;
  }

  /// Returns the saved stars for a particular level, or zero if unplayed.
  static int starsForLevel(String mode, int level) {
    if (level < 1) return 0;
    return loadLevelStars(mode)[level.toString()] ?? 0;
  }

  /// Saves a level's best rating. A lower replay score never replaces
  /// a previously earned higher score.
  static Future<void> saveLevelStars({
    required String mode,
    required int level,
    required int stars,
  }) async {
    if (level < 1) return;

    final old =
        loadProgress(mode) ??
        <String, dynamic>{'level': 1, 'levelsCompleted': 0};

    final savedStars = loadLevelStars(mode);
    final key = level.toString();
    final previousStars = savedStars[key] ?? 0;
    final bestStars = stars.clamp(0, 5).toInt();

    savedStars[key] = bestStars > previousStars ? bestStars : previousStars;

    await _storage.write(_progressKey(mode), {
      ...old,
      'levelStars': savedStars,
    });
  }

  // ---------------------------------------------------------------------------
  // Unlocked levels — independent for each mode
  // ---------------------------------------------------------------------------

  /// Returns the highest level the player can access in this mode.
  /// Level 1 is always unlocked.
  static int unlockedLevel(String mode) {
    final data = loadProgress(mode);

    final savedLevel = data?['level'];
    final completed = data?['levelsCompleted'];

    final level = savedLevel is num ? savedLevel.toInt() : 1;
    final levelsCompleted = completed is num ? completed.toInt() : 0;

    return [1, level, levelsCompleted + 1].reduce((a, b) => a > b ? a : b);
  }

  static bool isLevelUnlocked(String mode, int level) {
    return level >= 1 && level <= unlockedLevel(mode);
  }

  // ---------------------------------------------------------------------------
  // Save progress — preserve stars and never mix game modes
  // ---------------------------------------------------------------------------

  /// [level] is the level to resume from.
  /// When completing a level, GameController passes the next level here.
  /// Completion count and resume level never move backwards.
  static Future<void> saveProgress({
    required int level,
    required String mode,
    required int levelsCompleted,
  }) async {
    final old = loadProgress(mode);

    final oldLevelValue = old?['level'];
    final oldCompletedValue = old?['levelsCompleted'];

    final previousLevel = oldLevelValue is num ? oldLevelValue.toInt() : 1;

    final previousCompleted = oldCompletedValue is num
        ? oldCompletedValue.toInt()
        : 0;

    final requestedResumeLevel = level < 1 ? 1 : level;

    final safeCompleted = levelsCompleted
        .clamp(0, requestedResumeLevel - 1)
        .toInt();

    final highestCompleted = [
      previousCompleted,
      safeCompleted,
    ].reduce((a, b) => a > b ? a : b);

    final highestLevel = [
      1,
      previousLevel,
      requestedResumeLevel,
      highestCompleted + 1,
    ].reduce((a, b) => a > b ? a : b);

    // Preserve ratings when progress is saved.
    final oldStars = old?['levelStars'];
    final savedStars = oldStars is Map
        ? Map<String, dynamic>.from(oldStars)
        : <String, dynamic>{};

    await _storage.write(_progressKey(mode), {
      'level': highestLevel,
      'levelsCompleted': highestCompleted,
      'levelStars': savedStars,
    });
  }

  // ---------------------------------------------------------------------------
  // Clear progress
  // ---------------------------------------------------------------------------

  static Future<void> clearProgress(String mode) async {
    await _storage.remove(_progressKey(mode));
  }

  static Future<void> clearAllProgress(Iterable<String> modes) async {
    await Future.wait(modes.map(clearProgress));
  }

  // ---------------------------------------------------------------------------
  // Grid lines setting: one value for the entire game (all modes)
  // ---------------------------------------------------------------------------

  static const String _showGridKey = 'arrow_game_show_grid_lines';

  static bool loadShowGrid() {
    final value = _storage.read(_showGridKey);
    return value is bool ? value : false; // default: lines hidden
  }

  static Future<void> saveShowGrid(bool value) async {
    await _storage.write(_showGridKey, value);
  }
  // ---------------------------------------------------------------------------
  // Coins: one shared total, first-clear tracking per mode
  // ---------------------------------------------------------------------------

  static const String _coinsKey = 'arrow_game_total_coins';

  static String _coinLevelsKey(String mode) => 'arrow_game_coin_levels_$mode';

  /// Total coins across ALL modes.
  static int totalCoins() {
    final v = _storage.read(_coinsKey);
    return v is num ? v.toInt() : 0;
  }

  static Future<void> addCoins(int amount) async {
    if (amount <= 0) return;
    await _storage.write(_coinsKey, totalCoins() + amount);
  }

  /// True if this level already paid its reward in this mode.
  static bool isCoinLevelClaimed(String mode, int level) {
    final raw = _storage.read(_coinLevelsKey(mode));
    return raw is List && raw.any((e) => e is num && e.toInt() == level);
  }

  /// Marks the level as paid for this mode and adds the coins to the total.
  static Future<void> claimLevelCoins({
    required String mode,
    required int level,
    required int coins,
  }) async {
    final raw = _storage.read(_coinLevelsKey(mode));
    final claimed = raw is List
        ? raw.whereType<num>().map((e) => e.toInt()).toSet()
        : <int>{};

    claimed.add(level);

    final w1 = _storage.write(_coinLevelsKey(mode), claimed.toList());
    final w2 = addCoins(coins);
    await Future.wait([w1, w2]);
  }

  // ---------------------------------------------------------------------------
  // Restarts: one shared count for ALL modes
  // ---------------------------------------------------------------------------

  static const String _restartsKey = 'arrow_game_restarts_remaining';

  static int loadRestarts(int defaultValue) {
    final v = _storage.read(_restartsKey);
    return v is num ? v.toInt() : defaultValue;
  }

  static Future<void> saveRestarts(int value) async {
    await _storage.write(_restartsKey, value < 0 ? 0 : value);
  }

  // ---------------------------------------------------------------------------
  // Daily reward streak
  // ---------------------------------------------------------------------------

  static const String _dailyDayKey = 'arrow_game_daily_claim_day';
  static const String _dailyStreakKey = 'arrow_game_daily_streak_day';

  /// Streak day (1..7) that can be claimed now, or null if already claimed.
  static int? claimableDailyRewardDay(DateTime now) {
    final last = _storage.read(_dailyDayKey);
    final streak = _storage.read(_dailyStreakKey);

    return DailyReward.claimableDay(
      today: DailyReward.dayNumber(now),
      lastClaimDay: last is num ? last.toInt() : null,
      lastStreakDay: streak is num ? streak.toInt() : 0,
    );
  }

  static Future<void> claimDailyReward({
    required DateTime now,
    required int day,
    required int coins,
  }) async {
    if (claimableDailyRewardDay(now) == null) return;

    final writes = [
      _storage.write(_dailyDayKey, DailyReward.dayNumber(now)),
      _storage.write(_dailyStreakKey, day),
      addCoins(coins),
    ];
    await Future.wait(writes);
  }

  // ---------------------------------------------------------------------------
  // Daily puzzle
  // ---------------------------------------------------------------------------

  static const String _dailyPuzzleKey = 'arrow_game_daily_puzzle_day';

  /// True once the puzzle of [day] (or a later one) has been solved.
  static bool isDailyPuzzleSolved(int day) {
    final v = _storage.read(_dailyPuzzleKey);
    return v is num && v.toInt() >= day;
  }

  static Future<void> solveDailyPuzzle({
    required int day,
    required int coins,
  }) async {
    if (isDailyPuzzleSolved(day)) return;

    final writes = [_storage.write(_dailyPuzzleKey, day), addCoins(coins)];
    await Future.wait(writes);
  }

  // ---------------------------------------------------------------------------
  // Daily puzzle reminder
  // ---------------------------------------------------------------------------

  static const String _reminderKey = 'arrow_game_reminder_enabled';
  static const String _reminderAskedKey = 'arrow_game_reminder_asked';

  static bool isReminderEnabled() => _storage.read(_reminderKey) == true;

  /// True once the reminder has been turned on or off, by anyone.
  static bool isReminderChosen() => _storage.hasData(_reminderKey);

  static Future<void> setReminderEnabled(bool value) =>
      _storage.write(_reminderKey, value);

  /// The reminder is offered only once; after that it lives in Settings.
  static bool isReminderAsked() => _storage.read(_reminderAskedKey) == true;

  static Future<void> setReminderAsked() =>
      _storage.write(_reminderAskedKey, true);

  // ---------------------------------------------------------------------------
  // Optional update offer
  // ---------------------------------------------------------------------------

  static const String _updateOfferKey = 'arrow_game_update_offer';

  /// Version and day of the last offer, so it shows once a day.
  static String? lastUpdateOffer() => _storage.read<String>(_updateOfferKey);

  static Future<void> setLastUpdateOffer(String stamp) =>
      _storage.write(_updateOfferKey, stamp);

  // ---------------------------------------------------------------------------
  // Play streak
  // ---------------------------------------------------------------------------

  static const String _playDayKey = 'arrow_game_play_day';
  static const String _playStreakKey = 'arrow_game_play_streak';

  static int? lastPlayDay() => (_storage.read(_playDayKey) as num?)?.toInt();

  static int currentStreak(int today) => PlayStreak.current(
    today: today,
    lastDay: lastPlayDay(),
    count: (_storage.read(_playStreakKey) as num?)?.toInt() ?? 0,
  );

  /// Counts today. Returns the new streak, or null if today was counted
  /// already.
  static Future<int?> recordPlay(int today) async {
    final lastDay = lastPlayDay();
    if (lastDay != null && today <= lastDay) return null;

    final count = PlayStreak.afterPlaying(
      today: today,
      lastDay: lastDay,
      count: (_storage.read(_playStreakKey) as num?)?.toInt() ?? 0,
    );
    final writes = [
      _storage.write(_playDayKey, today),
      _storage.write(_playStreakKey, count),
    ];
    await Future.wait(writes);
    return count;
  }

  /// The streak that would be lost unless saved today, or 0.
  static int savableStreak(int today) {
    final count = (_storage.read(_playStreakKey) as num?)?.toInt() ?? 0;
    final canSave = PlayStreak.canSave(
      today: today,
      lastDay: lastPlayDay(),
      count: count,
    );
    return canSave ? count : 0;
  }

  /// Fills in the missed day: the streak is as if yesterday was played.
  static Future<void> saveStreak(int today) async {
    if (savableStreak(today) == 0) return;
    await _storage.write(_playDayKey, today - 1);
  }

  // ---------------------------------------------------------------------------
  // Coins for watching an ad
  // ---------------------------------------------------------------------------

  static const String _adCoinDayKey = 'arrow_game_ad_coin_day';
  static const String _adCoinCountKey = 'arrow_game_ad_coin_count';

  static int coinAdsUsed(int today) {
    if (_storage.read(_adCoinDayKey) != today) return 0;
    return (_storage.read(_adCoinCountKey) as num?)?.toInt() ?? 0;
  }

  static Future<void> addAdCoins({
    required int today,
    required int coins,
  }) async {
    final used = coinAdsUsed(today);
    final writes = [
      _storage.write(_coinsKey, totalCoins() + coins),
      _storage.write(_adCoinDayKey, today),
      _storage.write(_adCoinCountKey, used + 1),
    ];
    await Future.wait(writes);
  }

  // ---------------------------------------------------------------------------
  // Spending coins: hints and themes
  // ---------------------------------------------------------------------------

  /// Takes [amount] from the balance. Returns false if there are not enough.
  static Future<bool> spendCoins(int amount) async {
    final balance = totalCoins();
    if (amount < 0 || balance < amount) return false;

    await _storage.write(_coinsKey, balance - amount);
    return true;
  }

  static String _ownedThemesKey(String kind) => 'arrow_game_owned_$kind';
  static String _themeKey(String kind) => 'arrow_game_theme_$kind';

  /// [kind] is 'arrow' or 'board'. 'Classic' is free and always owned.
  static Set<String> ownedThemes(String kind) {
    final raw = _storage.read(_ownedThemesKey(kind));
    return {'Classic', if (raw is List) ...raw.whereType<String>()};
  }

  /// The equipped theme as saved by [equipTheme], or null for Classic.
  static Map<String, dynamic>? equippedTheme(String kind) {
    final raw = _storage.read(_themeKey(kind));
    return raw is Map ? Map<String, dynamic>.from(raw) : null;
  }

  static Future<bool> buyTheme(String kind, String name, int price) async {
    final owned = ownedThemes(kind);
    if (owned.contains(name)) return true;
    if (!await spendCoins(price)) return false;

    await _storage.write(_ownedThemesKey(kind), [...owned, name]);
    return true;
  }

  /// [colors] are ARGB values. Classic clears the saved theme.
  static Future<void> equipTheme(
    String kind,
    String name,
    Map<String, int> colors,
  ) {
    if (name == 'Classic') return _storage.remove(_themeKey(kind));
    return _storage.write(_themeKey(kind), {'name': name, ...colors});
  }
}
