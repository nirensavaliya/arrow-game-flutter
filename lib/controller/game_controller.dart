import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../animation/arrow_motion.dart';
import '../model/arrow_model.dart';
import '../model/coin_rules.dart';
import '../model/daily_puzzle.dart';
import '../model/daily_reward.dart';
import '../modes/game_mode.dart';
import '../modes/game_mode_config.dart';
import '../screen/level/level_design.dart';
import '../services/notification_service.dart';
import '../services/ads/ad_config.dart';
import '../services/analytics_service.dart';
import '../storage/game_storage.dart';
import '../services/remote_config_service.dart';
import '../services/vibration_service.dart';

class GameController extends GetxController {
  // Firebase Analytics
  void _track(String event, {Map<String, Object>? parameters}) {
    if (isDaily.value && parameters != null && parameters['mode'] != null) {
      parameters = {...parameters, 'mode': 'daily'};
    }
    unawaited(
      AnalyticsService.instance.logEvent(event, parameters: parameters),
    );
  }

  void _trackLevelFailed(String reason) {
    _track(
      'level_failed',
      parameters: {
        'level': level.value,
        'mode': selectedMode.value.name,
        'reason': reason,
      },
    );
  }

  static const double boardAspect = 0.82;

  // Firebase Remote Config shortcut.
  static RemoteConfigService get _rc => RemoteConfigService.instance;

  // ==================== AD MANAGEMENT ====================
  // Ad unit selection stays inside AdConfig. Ad loading/display/disposal
  // stays inside InterstitialAdService and RewardedAdService. These getters
  // expose the current Remote Config policy to screens and ad-related UI.

  /// Master switch for every ad placement in the game.
  bool get adsEnabled => _rc.adsEnabled;

  /// Use this before presenting any ad-related UI. The ad services must also
  /// check adsEnabled immediately before loading and showing an ad.
  bool get canShowAds => adsEnabled;
  bool get canShowInterstitial => AdConfig.interstitialEnabled;
  bool get canShowRewarded => AdConfig.rewardedEnabled;
  bool get canShowBanner => AdConfig.bannerEnabled;
  bool get canShowRewardedForHint => AdConfig.rewardedHintEnabled;
  bool get canShowRewardedForRestart => AdConfig.rewardedRestartEnabled;
  bool get canShowRewardedForBonus => AdConfig.rewardedBonusEnabled;
  bool get canShowRewardedForContinue => AdConfig.rewardedContinueEnabled;
  bool get canShowInterstitialAfterLevel =>
      AdConfig.levelCompleteInterstitialEnabled;

  /// Rewarded placement for hint / restart / continue ads in the current mode.
  /// Timed Challenge and Speed Run share one ID; Normal uses the standard ID.
  RewardedPlacement get rewardedPlacement =>
      timedMode ? RewardedPlacement.timer : RewardedPlacement.standard;

  /// Number of completed levels between interstitial opportunities.
  /// A value of 0 disables interstitial scheduling.
  int get interstitialEveryLevels => _rc.interstitialEveryLevels;

  // Timed Challenge tuning.
  static const int _baseTimeSeconds = 15;
  static const int _timePerArrowMs = 1200;
  static const int _minTimeSeconds = 15;
  static const int _maxTimeSeconds = 400;

  // Extra time based on playable cells and level complexity.
  static const double _timePerCellSeconds = 0.10;
  static const double _timePerComplexitySeconds = 0.8;

  // Speed Run duration comes from GameModeConfig.
  int get speedRunDurationSeconds =>
      GameModeConfig.forMode(GameMode.speedRun).sessionDurationSeconds;

  final wrongClicks = 0.obs;

  final level = 1.obs;

  /// True while the daily puzzle is on the board. It uses Normal Mode rules
  /// but never touches level progress or stars.
  final isDaily = false.obs;
  int _dailyDay = 0;
  final moves = 0.obs;
  final lives = 3.obs;
  final arrows = <ArrowModel>[].obs;

  final isWon = false.obs;
  final isGameOver = false.obs;
  final isAnimating = false.obs;
  final isPaused = false.obs;

  final message = 'Tap an arrow to clear its path'.obs;

  final totalArrows = 0.obs;
  final levelTitle = ''.obs;
  final levelCategory = ''.obs;

  final selectedMode = GameMode.normal.obs;

  GameModeConfig get modeConfig => GameModeConfig.forMode(selectedMode.value);

  bool get timedMode => modeConfig.hasTimer;

  bool get isTimedChallenge => selectedMode.value == GameMode.timedChallenge;

  bool get isSpeedRun => selectedMode.value == GameMode.speedRun;

  final levelsCompleted = 0.obs;
  final timeLeft = 0.obs;
  final totalTime = 0.obs;

  Timer? _timer;

  int _rows = 6;
  int _cols = 5;

  int get gridRows => _rows;

  int get gridCols => _cols;

  Set<int> maskCells = {};

  final RxSet<int> visibleDotCells = <int>{}.obs;

  int _generation = 0;
  int _running = 0;

  // Changes the arrow layout on restart. The design stays the same.
  int _variant = 0;

  // Hint system: values come from Firebase Remote Config.
  // Hints are earned by watching rewarded ads.
  int get hintsPerAd => _rc.hintsPerAd;
  /// Ads are off → nothing to earn hints with, so hints are free and unlimited.
  /// Hint ad switch off → hints are free and unlimited.
  bool get hintsFree => !canShowRewardedForHint;
  // ==================== RESTART LIMIT ====================
  // Values come from Firebase Remote Config.
  int get initialRestarts => _rc.initialRestarts;
  int get restartsPerAd => _rc.restartsPerAd;

  // Uses _rc directly because a field initializer cannot read instance getters.
  final restartsRemaining = GameStorage.loadRestarts(_rc.initialRestarts).obs;

  // ==================== MASTER ARROW ====================
// Values come from Firebase Remote Config.
  int get _masterEveryLevels => _rc.masterEveryLevels;
  int get _masterBonusMin => _rc.masterBonusMin;
  int get _masterBonusMax => _rc.masterBonusMax;

  /// Increases every time a master sweep finishes. The screen listens to it.
  final masterBonusEvent = 0.obs;
  int lastMasterBonusCount = 0;

  bool get hasMasterThisLevel =>
      _masterEveryLevels > 0 &&
          level.value > 1 &&
          level.value % _masterEveryLevels == 0;

  /// Marks one arrow that is free at the start as the master arrow.
  void _assignMasterArrow() {
    if (!hasMasterThisLevel || arrows.length < 6) return;

    final free = <int>[];
    for (var i = 0; i < arrows.length; i++) {
      if (!_isPathBlocked(i)) free.add(i);
    }
    if (free.isEmpty) return;

    final rng = math.Random(level.value * 31 + _variant * 7);
    final i = free[rng.nextInt(free.length)];
    arrows[i] = arrows[i].copyWith(isMaster: true);
  }

  /// First arrow that can leave right now (its exit path is clear).
  int _nextFreeArrow() {
    for (var i = 0; i < arrows.length; i++) {
      final a = arrows[i];
      if (!a.isActive || a.isMoving || a.isBlocked || a.isMaster) continue;
      if (_isPathBlocked(i)) continue;
      return i;
    }
    return -1;
  }

  /// After the master arrow is tapped, clears 4-5 more arrows whose path is
  /// clear. Each pick is checked again, so an arrow that was blocked by a
  /// cleared arrow can be picked next.
  Future<void> _masterSweep() async {
    final gen = _generation;
    final target =
        _masterBonusMin + math.Random().nextInt(_masterBonusMax - _masterBonusMin + 1);

    var cleared = 0;

    for (var k = 0; k < target; k++) {
      await Future.delayed(const Duration(milliseconds: 140));
      if (!_alive(gen) || isWon.value || isGameOver.value) break;

      final i = _nextFreeArrow();
      if (i == -1) break; // nothing else has a clear path

      unawaited(_animateArrowOut(i));
      cleared++;
    }

    if (cleared > 0 && _alive(gen)) {
      lastMasterBonusCount = cleared;
      masterBonusEvent.value++;
      _track('master_arrow_used', parameters: {
        'level': level.value,
        'mode': selectedMode.value.name,
        'bonus_cleared': cleared,
      });
      VibrationService.success();
    }
  }

  /// Uses one restart. Returns false when none are left.
  bool consumeRestart() {
    // Restart ads off → no way to earn more → no limit.
    if (!canShowRewardedForRestart) return true;


    if (restartsRemaining.value <= 0) return false;

    restartsRemaining.value--;
    unawaited(GameStorage.saveRestarts(restartsRemaining.value));
    return true;
  }

  /// Called after the player earns a rewarded ad.
  void grantRestartsFromAd() {
    if (!canShowRewardedForRestart) return;

    final granted = restartsPerAd;
    if (granted <= 0) return;

    restartsRemaining.value += granted;
    unawaited(GameStorage.saveRestarts(restartsRemaining.value));

    _track(
      'rewarded_restarts_granted',
      parameters: {
        'level': level.value,
        'mode': selectedMode.value.name,
        'restarts': granted,
      },
    );
    VibrationService.success();
  }

  final bonusClaimed = false.obs; // the reward was already doubled

  final hintsRemaining = RemoteConfigService.instance.initialHints.obs;
  final Rxn<ArrowModel> hintArrow = Rxn<ArrowModel>();

  Timer? _hintTimer;

  // Coins
  final earnedCoins = 0.obs; // reward of the level just won (shown in dialog)
  final coinBalance = 0.obs; // total across all modes
  final comboCoins = 0.obs; // combo coins collected in the current attempt
  bool _coinEligible = true; // false when this level already paid in this mode
  bool _rewardPaid = false;

  /// Combo coin values come from Firebase Remote Config.
  static int comboCoinsFor(int streak) {
    final rc = RemoteConfigService.instance;

    if (streak >= 10) return rc.comboCoins10;
    if (streak >= 7) return rc.comboCoins7;
    if (streak >= 5) return rc.comboCoins5;
    if (streak >= 4) return rc.comboCoins4;
    return 0; // combo 2 and 3 give no coins
  }

  /// Called by the screen when a combo streak finishes.
  /// Returns the coins granted (0 on a replayed level).
  int addComboCoins(int streak) {
    if (!_coinEligible || streak < 4) return 0;

    final room = CoinRules.comboCap(level.value) - comboCoins.value;
    final coins = math.min(comboCoinsFor(streak), room);
    if (coins <= 0) return 0;

    if (_rewardPaid) {
      // Level already won (last arrow's streak arrives after the win).
      comboCoins.value += coins;
      earnedCoins.value += coins;
      unawaited(GameStorage.addCoins(coins));
      coinBalance.value = GameStorage.totalCoins();
    } else {
      comboCoins.value += coins;
      _track(
        'coins_earned',
        parameters: {
          'amount': coins,
          'source': 'combo_after_completion',
          'level': level.value,
          'mode': selectedMode.value.name,
        },
      );
    }
    return coins;
  }

  /// Any win keeps the streak, replays included.
  Future<void> _recordPlay() async {
    if (isDaily.value) _track('daily_puzzle_solved');

    final days = await GameStorage.recordPlay(
      DailyReward.dayNumber(DateTime.now()),
    );
    if (days == null) return;

    _track('play_streak', parameters: {'days': days});
    // Tomorrow's reminder now mentions the streak.
    await NotificationService.instance.refresh();
  }

  void _payLevelReward() {
    if (!_coinEligible || _rewardPaid) {
      earnedCoins.value = 0;

      coinBalance.value = GameStorage.totalCoins();
      return;
    }

    _rewardPaid = true;

    final base = isDaily.value
        ? _rc.dailyPuzzleCoins
        : CoinRules.levelReward(level.value);
    final total = base + comboCoins.value;
    earnedCoins.value = total;
    _track(
      'coins_earned',
      parameters: {
        'amount': total,
        'source': 'level_completion',
        'level': level.value,
        'mode': selectedMode.value.name,
      },
    );

    unawaited(
      isDaily.value
          // Today needs no reminder any more.
          ? GameStorage.solveDailyPuzzle(
              day: _dailyDay,
              coins: total,
            ).then((_) => NotificationService.instance.refresh())
          : GameStorage.claimLevelCoins(
              mode: selectedMode.value.name,
              level: level.value,
              coins: total,
            ),
    );

    coinBalance.value = GameStorage.totalCoins();
  }

  // Arrows currently playing the bump animation.
  final Set<int> _bumping = <int>{};

  @override
  void onInit() {
    super.onInit();
    coinBalance.value = GameStorage.totalCoins();
    _restoreProgress(GameMode.normal);
  }

  @override
  void onClose() {
    _hintTimer?.cancel();
    _stopTimer();
    super.onClose();
  }

  /// Highlights a safe arrow for 3 seconds.
  /// Highlights a safe arrow for 3 seconds. Returns true if a hint was shown.
  bool showHint() {
    if (isWon.value || isGameOver.value) return false;

    if (!hintsFree && hintsRemaining.value <= 0) {
      Get.snackbar(
        'No Hints Left',
        'You have used all your hints.',
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 2),
      );
      return false;
    }

    // Cancel any previous hint.
    _hintTimer?.cancel();
    hintArrow.value = null;

    ArrowModel? candidate;

    for (var i = 0; i < arrows.length; i++) {
      final arrow = arrows[i];

      if (!arrow.isActive || arrow.isMoving || arrow.isBlocked) continue;
      if (_isPathBlocked(i)) continue;

      candidate = arrow;
      break;
    }

    if (candidate == null) {
      Get.snackbar(
        'No Hint Available',
        'Try again after the current animations finish.',
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 2),
      );
      return false;
    }

    // Only consume a hint when hints are limited (ads on).
    if (!hintsFree) hintsRemaining.value--;

    _track(
      'hint_used',
      parameters: {
        'level': level.value,
        'mode': selectedMode.value.name,
        'remaining_hints': hintsFree ? -1 : hintsRemaining.value,
        'free': hintsFree,
      },
    );
    hintArrow.value = candidate;

    VibrationService.success();

    _hintTimer = Timer(const Duration(seconds: 6), () {
      if (!isClosed) hintArrow.value = null;
    });

    return true;
  }

  // Clears the current arrow highlight.
  int get hintCoinPrice => _rc.hintCoinPrice;

  bool get canBuyHint =>
      hintCoinPrice > 0 && GameStorage.totalCoins() >= hintCoinPrice;

  /// Shows one hint paid with coins. Coins are taken only if a hint appears.
  bool buyHint() {
    if (!canBuyHint) return false;

    hintsRemaining.value++;
    if (!showHint()) {
      hintsRemaining.value--;
      return false;
    }

    final price = hintCoinPrice;
    unawaited(GameStorage.spendCoins(price));
    coinBalance.value = GameStorage.totalCoins();
    _track('hint_bought', parameters: {'price': price, 'level': level.value});
    return true;
  }

  void clearHint() {
    _hintTimer?.cancel();
    _hintTimer = null;
    hintArrow.value = null;
  }

  /// Called after the player earns a rewarded ad. Gives hintsPerAd hints
  /// (Remote Config, default 1).
  void grantHintFromAd() {
    // A rewarded callback must not grant anything if ads were disabled
    // remotely while the ad was loading or being shown.
    if (!canShowRewardedForHint) return;
    final granted = hintsPerAd;
    if (granted <= 0) return;

    hintsRemaining.value += granted;
    _track(
      'rewarded_hint_granted',
      parameters: {
        'level': level.value,
        'mode': selectedMode.value.name,
        'hints': granted,
      },
    );
    message.value = 'You got $granted hint!';
    VibrationService.success();
  }

  // Progress storage
  void _restoreProgress(GameMode mode) {
    _stopTimer();

    isDaily.value = false;
    selectedMode.value = mode;

    final saved = GameStorage.loadProgress(mode.name);

    level.value = (saved?['level'] as num?)?.toInt() ?? 1;

    levelsCompleted.value = (saved?['levelsCompleted'] as num?)?.toInt() ?? 0;

    // Reset temporary state for the newly opened mode.
    wrongClicks.value = 0;
    moves.value = 0;
    lives.value = GameModeConfig.forMode(mode).startingLives;

    isWon.value = false;
    isGameOver.value = false;
    isAnimating.value = false;

    if (mode == GameMode.speedRun) {
      final duration = GameModeConfig.forMode(mode).sessionDurationSeconds;

      totalTime.value = duration;
      timeLeft.value = duration;
    } else {
      totalTime.value = 0;
      timeLeft.value = 0;
    }

    loadLevel(startNewSession: true);
  }

  Future<void> _saveProgress({bool completedLevel = false}) async {
    if (isDaily.value) return;

    await GameStorage.saveProgress(
      level: completedLevel ? level.value + 1 : level.value,
      mode: selectedMode.value.name,
      levelsCompleted: levelsCompleted.value,
    );
  }

  Future<void> resetAllProgress() async {
    _stopTimer();

    // Invalidate animations currently running.
    _generation++;

    await Future.wait([
      GameStorage.clearProgress(GameMode.normal.name),
      GameStorage.clearProgress(GameMode.timedChallenge.name),
      GameStorage.clearProgress(GameMode.speedRun.name),
    ]);

    if (isClosed) return;

    // Reset the active mode and reload Level 1.
    _restoreProgress(selectedMode.value);
  }

  // Game mode and timer
  void startMode(GameMode mode) {
    _track('game_mode_selected', parameters: {'mode': mode.name});
    unawaited(AnalyticsService.instance.setGameMode(mode.name));

    _restoreProgress(mode);
  }

  // Pause the countdown in Timed Challenge and Speed Run.
  void pauseGame() {
    if (!timedMode) return;
    if (isPaused.value || isWon.value || isGameOver.value) return;

    isPaused.value = true;
    _stopTimer();

    VibrationService.tap();
  }

  // Resume the countdown from the remaining time.
  void resumeGame() {
    if (!timedMode) return;
    if (!isPaused.value || isWon.value || isGameOver.value) return;

    isPaused.value = false;
    _startTimer();

    VibrationService.tap();
  }

  // Toggle between paused and running states.
  void togglePause() {
    if (isPaused.value) {
      resumeGame();
    } else {
      pauseGame();
    }
  }

  /// Stop the timer when leaving the game screen.
  void pauseTimer() {
    _stopTimer();
    isPaused.value = false;
  }

  int _timeForLevel(int lvl, int arrowCount) {
    final design = LevelDesigns.forLevel(lvl);
    final grid = design.toGrid(boardAspect);
    final cellCount = grid.allowed.length;

    var seconds = _baseTimeSeconds;

    seconds += (arrowCount * _timePerArrowMs / 1000).round();
    seconds += (cellCount * _timePerCellSeconds).round();

    final difficulty = LevelDesigns.difficultyForLevel(lvl);

    switch (difficulty) {
      case 'Tutorial':
        seconds += 5;
        break;
      case 'Very Easy':
        seconds += 2;
        break;
      case 'Easy':
        seconds += 3;
        break;
      case 'Easy+':
        seconds += 5;
        break;
      case 'Normal':
        seconds += 7;
        break;
      case 'Medium':
        seconds += 10;
        break;
      case 'Medium-Hard':
        seconds += 15;
        break;
      case 'Hard':
        seconds += 20;
        break;
      case 'Very Hard':
        seconds += 25;
        break;
      case 'Expert':
        seconds += 30;
        break;
    }

    seconds += (math.max(0, lvl - 1) * _timePerComplexitySeconds).round();

    return seconds.clamp(_minTimeSeconds, _maxTimeSeconds).toInt();
  }

  void _startTimer() {
    _stopTimer();

    if (!timedMode ||
        timeLeft.value <= 0 ||
        isGameOver.value ||
        isWon.value ||
        isPaused.value) {
      return;
    }

    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (isClosed || isGameOver.value || isWon.value || isPaused.value) {
        _stopTimer();
        return;
      }

      timeLeft.value = math.max(0, timeLeft.value - 1);

      if (timeLeft.value <= 0) {
        _timeUp();
      }
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void _timeUp() {
    if (isGameOver.value) return;

    _stopTimer();
    _trackLevelFailed('time_up');

    timeLeft.value = 0;
    isWon.value = false;
    isGameOver.value = true;

    message.value = isSpeedRun
        ? 'Speed Run finished! Time is up.'
        : 'Time is up! Restart and try again.';

    VibrationService.gameOver();
  }

  // Five-star rating system.
  int get resultStars {
    if (!isWon.value) return 0;

    final total = totalTime.value;
    final ratio = total <= 0 ? 0.0 : timeLeft.value / total;

    if (isSpeedRun) {
      if (ratio >= 0.75) return 5;
      if (ratio >= 0.50) return 4;
      if (ratio >= 0.35) return 3;
      if (ratio >= 0.20) return 2;
      return 1;
    }

    if (isTimedChallenge) {
      if (wrongClicks.value == 0 && ratio >= 0.75) return 5;
      if (ratio >= 0.50 && wrongClicks.value <= 1) return 4;
      if (ratio >= 0.25 && wrongClicks.value <= 2) return 3;
      if (ratio > 0 && wrongClicks.value <= 4) return 2;
      return 1;
    }

    // Normal Mode rewards a clean clear and remaining lives.
    final mistakes = math.max(0, moves.value - totalArrows.value);

    if (lives.value >= modeConfig.startingLives && mistakes == 0) {
      return 5;
    }
    if (lives.value >= 2 && mistakes <= 1) return 4;
    if (lives.value >= 1 && mistakes <= 2) return 3;
    if (lives.value >= 1 && mistakes <= 4) return 2;

    return 1;
  }

  // Level loading
  //
  // [newLayout] = true (restart) builds a different arrow layout on the same
  // design. Any other load resets to the level's default layout.
  void loadLevel({bool startNewSession = false, bool newLayout = false}) {
    // Do not allow a finished Speed Run to be revived by loading
    // another level. Start a new run through startMode().
    if (isSpeedRun && isGameOver.value && !startNewSession && !newLayout) {
      return;
    }

    // Restart = new arrow layout. Any other load = default layout.
    // The daily puzzle keeps one layout for the whole day.
    _variant = isDaily.value
        ? DailyPuzzle.variantFor(_dailyDay)
        : (newLayout ? _variant + 1 : 0);

    // Stop the previous level's timer before loading the next level.
    _stopTimer();
    clearHint();

    _generation++;
    _running = 0;
    _bumping.clear();

    moves.value = 0;
    lives.value = modeConfig.startingLives;

    // Timed Challenge resets wrong clicks each level.
    // Speed Run retains wrong clicks across levels.
    if (!isSpeedRun) {
      wrongClicks.value = 0;
    }

    isWon.value = false;
    isGameOver.value = false;
    isAnimating.value = false;
    isPaused.value = false;

    // Coins: only the first clear of this level in THIS mode pays.
    earnedCoins.value = 0;
    comboCoins.value = 0;
    bonusClaimed.value = false; // <-- add
    _rewardPaid = false;
    _coinEligible = isDaily.value
        ? !GameStorage.isDailyPuzzleSolved(_dailyDay)
        : !GameStorage.isCoinLevelClaimed(
            selectedMode.value.name,
            level.value,
          );
    coinBalance.value = GameStorage.totalCoins();

    message.value = 'Tap an arrow to clear its path';

    visibleDotCells.clear();

    arrows.assignAll(_generateLevel(level.value));
    totalArrows.value = arrows.length;
    _assignMasterArrow();          // <-- add
    if (isSpeedRun) {
      final duration = modeConfig.sessionDurationSeconds;

      totalTime.value = duration;
      timeLeft.value = duration;
      _startTimer();
    } else if (isTimedChallenge) {
      totalTime.value = _timeForLevel(level.value, arrows.length);
      timeLeft.value = totalTime.value;
      _startTimer();
    } else {
      totalTime.value = 0;
      timeLeft.value = 0;
    }
    _track(
      'level_started',
      parameters: {
        'level': level.value,
        'mode': selectedMode.value.name,
        'arrows': arrows.length,
      },
    );
  }

  void _startRun() {
    _running++;
    isAnimating.value = true;
  }

  void _endRun(int gen) {
    if (gen != _generation) return;

    _running = math.max(0, _running - 1);
    isAnimating.value = _running > 0;
  }

  bool _alive(int gen) => !isClosed && gen == _generation;

  int _indexOf(List<Offset> points) {
    return arrows.indexWhere((a) => identical(a.points, points));
  }

  // Dot reveal
  void _revealArrowDots(ArrowModel arrow) {
    if (_cols <= 0 || _rows <= 0) return;

    final cells = <int>{};

    for (final point in arrow.points) {
      final col = (point.dx * _cols - 0.5).round();
      final row = (point.dy * _rows - 0.5).round();

      if (col < 0 || col >= _cols || row < 0 || row >= _rows) {
        continue;
      }

      final cell = row * _cols + col;

      if (maskCells.contains(cell)) {
        cells.add(cell);
      }
    }

    visibleDotCells.addAll(cells);
  }

  void _revealArrowDotsProgress(ArrowModel arrow, double progress) {
    if (_cols <= 0 || _rows <= 0 || arrow.points.isEmpty) return;

    final normalizedProgress = progress.clamp(0.0, 1.0);
    final pointCount = arrow.points.length;

    final visibleCount = math.max(1, (pointCount * normalizedProgress).ceil());

    final cells = <int>{};

    for (var i = 0; i < visibleCount && i < pointCount; i++) {
      final point = arrow.points[i];

      final col = (point.dx * _cols - 0.5).round();
      final row = (point.dy * _rows - 0.5).round();

      if (col < 0 || col >= _cols || row < 0 || row >= _rows) {
        continue;
      }

      final cell = row * _cols + col;

      if (maskCells.contains(cell)) {
        cells.add(cell);
      }
    }

    visibleDotCells.addAll(cells);
  }

  // ===========================================================================
  // LEVEL GENERATION
  //
  //  * Arrow count follows the level curve but is never lower than what keeps
  //    every arrow short enough (cells / maxPathLength).
  //  * Several attempts are made; the one with the exact arrow count, the
  //    fewest uncovered cells and a free-arrow count nearest the target wins.
  //  * The winner is then tuned by reversing individual arrows until the
  //    number of arrows that are OPEN at the start (free to tap) falls inside
  //    the target range for the level AND its design:
  //
  //        open target = open count(level) * design factor
  //
  //  * Levels 1-20: the open count falls smoothly as levels rise.
  //  * Levels 21+ (DECOY MODE): the open count RISES again, so many arrows
  //    are open at the start. But most of those open arrows are decoys:
  //    clearing them does not unlock anything. Only a few "key" open arrows
  //    free the next arrows of the chain. The player must think and search
  //    for the arrow that really opens the next step, instead of tapping
  //    any open arrow.
  //
  //  * Every tuning step is checked, so the level always stays solvable.
  // ===========================================================================

  // ---------------------------------------------------------------------------
  // OPEN ARROWS AT THE START (level wise + design wise)
  //
  //   open target = table(level) * design factor
  //
  // The range is floor(target)..ceil(target) (always at least a 2-wide
  // window). Every tuning step keeps the level solvable.
  // ---------------------------------------------------------------------------

  // (level, open arrows for a typical design). Values between key points are
  // interpolated, so the open count changes with no jumps.
  //
  // Up to level 20 the open count goes down (easy -> harder).
  // After level 20 it goes UP: many open arrows, but most are decoys
  // (see _decoyMode), so the level gets harder, not easier.
  // Procedural open-arrow target. It grows smoothly with level number;
  // no hand-authored progression table is required.
  static const int _decoyFromLevel = 11;

  bool _decoyMode = false;

  double _openCountForLevel(int lvl) {
    final l = math.max(1, lvl).toInt();
    final progress = (l - 1).toDouble();
    return 1.0 + 0.72 * math.sqrt(progress) + 0.16 * progress;
  }

  /// Share of playable cells that touch the outside of the design (the board
  /// border, a hole, a slit or a thin part). Thin and detailed designs score
  /// high, solid designs score low.
  double _edgeRatio(LevelGrid grid) {
    if (grid.cellCount == 0) return 0;

    var edge = 0;

    for (final id in grid.allowed) {
      final x = id % grid.cols;
      final y = id ~/ grid.cols;

      if (!grid.contains(x - 1, y) ||
          !grid.contains(x + 1, y) ||
          !grid.contains(x, y - 1) ||
          !grid.contains(x, y + 1)) {
        edge++;
      }
    }

    return edge / grid.cellCount;
  }

  /// Open-arrow multiplier for a design: about 0.9 for an average silhouette,
  /// up to 1.1 for thin / holey ones, down to 0.7 for solid blocks.
  double _designOpenFactor(LevelGrid grid) {
    return (0.9 + (_edgeRatio(grid) - 0.30) * 0.5).clamp(0.7, 1.1).toDouble();
  }

  /// Target range of arrows that are open (tappable) at the start.
  ///
  /// Based on the level (table), the arrow count of the level and the design
  /// (edge exposure of the silhouette).
  (int, int) _openRange(int lvl, LevelGrid grid, int arrowCount) {
    final count = math.max(1, arrowCount);

    final target = _openCountForLevel(lvl) * _designOpenFactor(grid);

    var lo = math.max(1, target.floor());
    var hi = math.max(lo, target.ceil());

    // Always keep a small window, so tuning can succeed.
    if (hi == lo) hi = lo + 1;

    // Many open arrows (decoy levels) get a wider window so tuning succeeds.
    if (lvl >= _decoyFromLevel) hi = hi + 1;

    hi = math.min(hi, count);
    lo = math.min(lo, hi);

    return (lo, hi);
  }

  /// Longest allowed arrow, in cells. Shorter arrows = more arrows = harder.
  int _maxPathLength(int lvl) {
    if (lvl <= 80) {
      return (5 + lvl ~/ 4).clamp(5, 12).toInt();
    }

    final reduction = (lvl - 80) ~/ 10;

    return (12 - reduction).clamp(8, 12).toInt();
  }

  /// Number of arrows whose exit ray touches no other arrow (free at start).
  int _countFreeArrows(List<List<int>> paths, int cols, int rows) {
    return _analyze(paths, cols, rows).$1;
  }

  /// Maps every board cell to the index of the arrow that covers it.
  Map<int, int> _ownerMap(List<List<int>> paths) {
    final owner = <int, int>{};

    for (var i = 0; i < paths.length; i++) {
      for (final id in paths[i]) {
        owner[id] = i;
      }
    }

    return owner;
  }

  /// Arrows that sit on the exit ray of [path] (the arrows blocking it).
  Set<int> _blockersOf(
      List<int> path,
      int self,
      Map<int, int> owner,
      int cols,
      int rows,
      ) {
    final deps = <int>{};

    if (path.length < 2) return deps;

    final head = path.last;
    final prev = path[path.length - 2];

    final dr = head ~/ cols - prev ~/ cols;
    final dc = head % cols - prev % cols;

    var r = head ~/ cols + dr;
    var c = head % cols + dc;

    while (r >= 0 && r < rows && c >= 0 && c < cols) {
      final o = owner[r * cols + c];
      if (o != null && o != self) deps.add(o);
      r += dr;
      c += dc;
    }

    return deps;
  }

  /// Returns (free arrows at start, solvable, complexity) for a blocker graph.
  ///
  /// The level is solvable if arrows can be removed one by one, each time
  /// taking an arrow whose blockers are already gone.
  ///
  /// complexity = longest unlock chain * 100000 + total blockers * 4
  ///              + multi-blocked arrows * 40 - single-blocked arrows * 80
  ///              - choices * 30.
  ///
  /// Arrows with exactly ONE blocker are easy ("clear one, the next opens"),
  /// so they are penalised. Arrows with 2+ blockers need several clears first,
  /// so they are rewarded. "choices" grows when layers of the unlock order are
  /// wide (many safe arrows to pick from at once), so subtracting it favours
  /// narrow, sequential layouts.
  ///
  /// In decoy mode (levels above 20) there is one more term:
  ///   - keyOpen * 500
  /// keyOpen = open arrows that block at least one other arrow (clearing them
  /// unlocks something). Fewer of them means most open arrows are decoys, and
  /// the player has to find the few arrows that really lead to the next step.
  (int, bool, int) _evaluate(List<Set<int>> deps) {
    final n = deps.length;

    final waiting = List<int>.filled(n, 0);
    final depthOf = List<int>.filled(n, 0);
    final dependents = List.generate(n, (_) => <int>[]);

    var free = 0;
    var totalDeps = 0;
    final queue = <int>[];

    for (var i = 0; i < n; i++) {
      waiting[i] = deps[i].length;
      totalDeps += deps[i].length;

      for (final j in deps[i]) {
        dependents[j].add(i);
      }

      if (deps[i].isEmpty) {
        free++;
        queue.add(i);
      }
    }

    // Open arrows that unlock at least one other arrow ("key" arrows).
    var keyOpen = 0;

    for (var i = 0; i < n; i++) {
      if (deps[i].isEmpty && dependents[i].isNotEmpty) keyOpen++;
    }

    var cursor = 0;
    var maxDepth = 0;

    while (cursor < queue.length) {
      final done = queue[cursor++];

      for (final next in dependents[done]) {
        depthOf[next] = math.max(depthOf[next], depthOf[done] + 1);
        maxDepth = math.max(maxDepth, depthOf[next]);

        waiting[next]--;
        if (waiting[next] == 0) queue.add(next);
      }
    }

    final solvable = queue.length == n;

    // Width of each layer = how many safe arrows the player can pick from
    // at that stage. Narrow layers = more sequential play.
    var choices = 0;

    // Taper penalty (hard mode only): the later a layer is in the unlock
    // order, the more a wide layer is punished. Early layers may be wide
    // (many open arrows, mostly decoys), late layers must be narrow, so the
    // player has fewer and fewer free choices as the board empties.
    var taperPenalty = 0;

    if (solvable) {
      final width = List<int>.filled(maxDepth + 1, 0);

      for (final i in queue) {
        width[depthOf[i]]++;
      }

      for (var d = 0; d < width.length; d++) {
        final w = width[d];
        choices += w * (w + 1) ~/ 2;

        if (_decoyMode && maxDepth > 0 && w > 1) {
          // d / maxDepth goes from 0 (start) to 1 (end of the level).
          taperPenalty += ((w - 1) * 600 * d) ~/ maxDepth;
        }
      }
    }

    var singles = 0; // arrows with ONE blocker (easy: clear one, next opens)
    var multi = 0; // arrows with 2+ blockers (hard: needs several clears)

    for (final d in deps) {
      if (d.length == 1) {
        singles++;
      } else if (d.length >= 2) {
        multi++;
      }
    }

    // Decoy mode: many open arrows, but only a few of them unlock anything.
    // The unlock-chain depth term (100000 per step) still dominates.
    final decoyPenalty = _decoyMode ? keyOpen * 500 : 0;

    // Hard mode rewards arrows that need several clears first much more.
    final multiWeight = _decoyMode ? 120 : 40;

    // Fewer singles, more multi-blocked arrows, narrow frontier.
    return (
    free,
    solvable,
    maxDepth * 100000 +
        totalDeps * 4 +
        multi * multiWeight -
        singles * 80 -
        choices * 30 -
        decoyPenalty -
        taperPenalty,
    );
  }

  (int, bool, int) _analyze(List<List<int>> paths, int cols, int rows) {
    final owner = _ownerMap(paths);

    return _evaluate([
      for (var i = 0; i < paths.length; i++)
        _blockersOf(paths[i], i, owner, cols, rows),
    ]);
  }

  /// Reverses individual arrows (swapping head and tail).
  ///
  /// Reversing an arrow never changes which cells are covered, so only that
  /// arrow's own blockers change. That makes every trial cheap, which allows
  /// a much deeper search.
  ///
  /// Phase 1: bring the open-arrow count into [minOpen]..[maxOpen].
  /// Phase 2: keep it there while pushing complexity up. Sideways moves are
  /// allowed so the search can escape dead ends.
  ///
  /// Returns (paths, complexity, remaining open-count error).
  (List<List<int>>, int, int) _tuneOpenness({
    required List<List<int>> paths,
    required int cols,
    required int rows,
    required int minOpen,
    required int maxOpen,
    required math.Random rng,
  }) {
    final n = paths.length;
    if (n < 2) return (paths, 0, 0);

    final lo = math.min(minOpen, n);
    final hi = math.min(maxOpen, n);

    int errorOf(int free) {
      if (free < lo) return lo - free;
      if (free > hi) return free - hi;
      return 0;
    }

    final owner = _ownerMap(paths);
    final work = [for (final p in paths) List<int>.from(p)];
    final deps = [
      for (var i = 0; i < n; i++) _blockersOf(work[i], i, owner, cols, rows),
    ];

    final start = _evaluate(deps);
    if (!start.$2) return (paths, 0, 1 << 20);

    (int, bool, int) flip(int i) {
      work[i] = work[i].reversed.toList();
      deps[i] = _blockersOf(work[i], i, owner, cols, rows);
      return _evaluate(deps);
    }

    void undo(int i) {
      work[i] = work[i].reversed.toList();
      deps[i] = _blockersOf(work[i], i, owner, cols, rows);
    }

    var error = errorOf(start.$1);
    var complexity = start.$3;

    // Phase 1: reach the open-arrow range.
    var budget = 6000;
    var improved = true;

    while (error > 0 && improved && budget > 0) {
      improved = false;

      final order = List<int>.generate(n, (i) => i)..shuffle(rng);

      for (final i in order) {
        if (error == 0 || budget <= 0) break;
        budget--;

        final r = flip(i);
        final e = errorOf(r.$1);

        if (r.$2 && e < error) {
          error = e;
          complexity = r.$3;
          improved = true;
        } else {
          undo(i);
        }
      }
    }

    // Phase 2: make the interior harder without opening more arrows.
    // In decoy mode this also pushes the open arrows to be decoys.
    var budget2 = _decoyMode ? 30000 : 15000;
    var stale = 0;

    while (budget2 > 0 && stale < 4) {
      var gained = false;

      final order = List<int>.generate(n, (i) => i)..shuffle(rng);

      for (final i in order) {
        if (budget2 <= 0) break;
        budget2--;

        final r = flip(i);
        final e = errorOf(r.$1);

        final valid = r.$2 && e <= error;
        final better = valid && (e < error || r.$3 > complexity);
        final sideways = valid && e == error && r.$3 == complexity;

        if (better) {
          error = e;
          complexity = r.$3;
          gained = true;
        } else if (sideways && rng.nextDouble() < 0.3) {
          // Keep the flip: same difficulty, different layout.
        } else {
          undo(i);
        }
      }

      stale = gained ? 0 : stale + 1;
    }

    return (work, complexity, error);
  }

  List<ArrowModel> _generateLevel(int lvl) {
    final design = LevelDesigns.forLevel(lvl);
    final grid = design.toGrid(boardAspect);

    final cols = grid.cols;
    final rows = grid.rows;
    final allowed = grid.allowed;

    levelTitle.value = design.name;
    levelCategory.value = design.category;
    maskCells = allowed;

    _cols = cols;
    _rows = rows;

    if (allowed.isEmpty) return const [];

    List<List<int>>? paths;

    // Level 1 and every later level use the same procedural path builder.
    paths = _bestPaths(lvl, grid);

    return [
      for (final p in paths)
        ArrowModel(
          points: [
            for (final id in p)
              Offset((id % cols + 0.5) / cols, (id ~/ cols + 0.5) / rows),
          ],
        ),
    ];
  }

  List<List<int>> _bestPaths(int lvl, LevelGrid grid) {
    final allowed = grid.allowed;
    final cells = allowed.length;
    final maxLen = _maxPathLength(lvl);

    // Levels above 20: many open arrows, most of them decoys.
    _decoyMode = lvl >= _decoyFromLevel;

    var target = LevelDesigns.safeArrowCount(lvl, grid, cellsPerArrow: 2);

    // Keep arrows short enough that the board stays busy.
    if (lvl > 1) {
      target = math.max(target, (cells / maxLen).ceil());
    }

    target = target
        .clamp(1, math.max(1, math.min(LevelDesigns.maxArrows, cells ~/ 2)))
        .toInt();

    // Open arrows at the start depend on the level, the design and the
    // final arrow count.
    final (minOpen, maxOpen) = _openRange(lvl, grid, target);
    final openMid = (minOpen + maxOpen) / 2;

    // Multiplies every picked arrow length; calibrated below so the arrow
    // count lands on the level's target.
    var lengthScale = 1.0;

    final candidates = <(double, List<List<int>>, math.Random)>[];

    for (var attempt = 0; attempt < 12; attempt++) {
      // _variant changes on every restart, so the same design gets a
      // different arrow layout.
      final seed = lvl * 7919 + 13 + attempt * 104729 + _variant * 1299709;
      final rng = math.Random(seed);

      final paths = _buildPaths(
        cols: grid.cols,
        rows: grid.rows,
        allowed: allowed,
        lengthScale: lengthScale,
        maxLen: maxLen,
        rng: rng,
      );

      var covered = 0;
      for (final p in paths) {
        covered += p.length;
      }

      final uncovered = cells - covered;
      final countError = (paths.length - target).abs();
      final free = _countFreeArrows(paths, grid.cols, grid.rows);

      // Uncovered cells hurt the shape the most, so weight them higher.
      // Free arrows only need to be near the target; tuning finishes the job.
      final score =
          countError + uncovered * 3.0 + (free - openMid).abs() * 0.25;

      candidates.add((score, paths, math.Random(seed + 1)));

      if (uncovered == 0 && countError <= math.max(1, target ~/ 20)) {
        break;
      }

      // Calibrate: too many arrows -> longer paths, too few -> shorter.
      if (paths.isNotEmpty) {
        lengthScale = (lengthScale * paths.length / target).clamp(0.5, 2.0);
      }
    }

    candidates.removeWhere((c) => c.$2.isEmpty);
    if (candidates.isEmpty) return const [];

    candidates.sort((a, b) => a.$1.compareTo(b.$1));

    // Tune the best layouts and keep whichever is hardest.
    var bestPaths = candidates.first.$2;
    var bestError = 1 << 30;
    var bestComplexity = -(1 << 30);

    for (final c in candidates.take(4)) {
      if (c.$1 > candidates.first.$1 + 4) continue;

      final r = _tuneOpenness(
        paths: c.$2,
        cols: grid.cols,
        rows: grid.rows,
        minOpen: minOpen,
        maxOpen: maxOpen,
        rng: c.$3,
      );

      if (r.$3 < bestError || (r.$3 == bestError && r.$2 > bestComplexity)) {
        bestPaths = r.$1;
        bestError = r.$3;
        bestComplexity = r.$2;
      }
    }

    return bestPaths;
  }

  List<List<int>> _buildPaths({
    required int cols,
    required int rows,
    required Set<int> allowed,
    required double lengthScale,
    required int maxLen,
    required math.Random rng,
  }) {
    const dirs = [(-1, 0), (1, 0), (0, -1), (0, 1)];

    final occ = <int>{};
    final paths = <List<int>>[];
    final rays = <Set<int>>[];

    Set<int> rayCells(int head, (int, int) d) {
      final out = <int>{};

      var r = head ~/ cols + d.$1;
      var c = head % cols + d.$2;

      while (r >= 0 && r < rows && c >= 0 && c < cols) {
        out.add(r * cols + c);
        r += d.$1;
        c += d.$2;
      }

      return out;
    }

    bool rayClear(int head, (int, int) d, Set<int> occupied, Set<int> seen) {
      var r = head ~/ cols + d.$1;
      var c = head % cols + d.$2;

      while (r >= 0 && r < rows && c >= 0 && c < cols) {
        final id = r * cols + c;

        if (occupied.contains(id) || seen.contains(id)) {
          return false;
        }

        r += d.$1;
        c += d.$2;
      }

      return true;
    }

    int freeNeighbours(int id, Set<int> seen) {
      final r = id ~/ cols;
      final c = id % cols;
      var count = 0;

      for (final d in dirs) {
        final nr = r + d.$1;
        final nc = c + d.$2;

        if (nr < 0 || nr >= rows || nc < 0 || nc >= cols) {
          continue;
        }

        final nid = nr * cols + nc;

        if (allowed.contains(nid) &&
            !occ.contains(nid) &&
            !seen.contains(nid)) {
          count++;
        }
      }

      return count;
    }

    double cx = 0;
    double cy = 0;

    for (final id in allowed) {
      cx += id % cols;
      cy += id ~/ cols;
    }

    cx /= allowed.length;
    cy /= allowed.length;

    final dist = {
      for (final id in allowed)
        id:
        math.sqrt(
          math.pow(id % cols - cx, 2) + math.pow(id ~/ cols - cy, 2),
        ) +
            rng.nextDouble() * 1.5,
    };

    final starts = allowed.toList()
      ..sort((a, b) => dist[a]!.compareTo(dist[b]!));

    // Pass 1: snake-shaped arrows. Lengths follow a fixed mix:
    //   short  (2 .. ~25% of max)   10%
    //   medium (up to ~60% of max)  55%
    //   long   (up to max)          35%
    final shortMax = math.max(2, (maxLen * 0.25).round());
    final mediumMax = math.max(shortMax + 1, (maxLen * 0.60).round());
    final longMin = math.min(mediumMax + 1, maxLen);

    int pickLength() {
      final roll = rng.nextDouble();

      int lo;
      int hi;

      if (roll < 0.10) {
        lo = 2;
        hi = shortMax;
      } else if (roll < 0.65) {
        lo = shortMax + 1;
        hi = mediumMax;
      } else {
        lo = longMin;
        hi = maxLen;
      }

      final base = lo + rng.nextInt(math.max(1, hi - lo + 1));

      return (base * lengthScale).round().clamp(2, maxLen).toInt();
    }

    for (final s in starts) {
      if (occ.contains(s)) continue;

      for (var attempt = 0; attempt < 14; attempt++) {
        final path = <int>[s];
        final seen = <int>{s};
        final target = pickLength();

        var bestLen = 0;
        var bestDepth = -1;
        (int, int) bestDir = (0, 0);

        while (path.length < target) {
          final r = path.last ~/ cols;
          final c = path.last % cols;

          final opts = <(int, int)>[];

          for (final d in dirs) {
            final nr = r + d.$1;
            final nc = c + d.$2;

            if (nr < 0 || nr >= rows || nc < 0 || nc >= cols) {
              continue;
            }

            final id = nr * cols + nc;

            if (!allowed.contains(id)) continue;
            if (occ.contains(id) || seen.contains(id)) continue;

            opts.add(d);
          }

          if (opts.isEmpty) break;

          late (int, int) d;

          if (rng.nextDouble() < 0.75) {
            var minN = 99;
            var best = <(int, int)>[];

            for (final o in opts) {
              final id = (r + o.$1) * cols + (c + o.$2);
              final n = freeNeighbours(id, seen);

              if (n < minN) {
                minN = n;
                best = [o];
              } else if (n == minN) {
                best.add(o);
              }
            }

            d = best[rng.nextInt(best.length)];
          } else {
            d = opts[rng.nextInt(opts.length)];
          }

          final nid = (r + d.$1) * cols + (c + d.$2);

          path.add(nid);
          seen.add(nid);

          // Prefer heads whose exit ray runs deep across the board.
          if (rayClear(nid, d, occ, seen)) {
            final depth = rayCells(nid, d).length;

            if (depth >= bestDepth) {
              bestDepth = depth;
              bestLen = path.length;
              bestDir = d;
            }
          }
        }

        if (bestLen >= 2) {
          final used = path.sublist(0, bestLen);

          occ.addAll(used);
          paths.add(used);
          rays.add(rayCells(used.last, bestDir));

          break;
        }
      }
    }

    // Attach leftover cells to neighbouring arrow tails.
    void absorbLeftovers() {
      var absorbed = true;

      while (absorbed) {
        absorbed = false;

        for (final cell in starts) {
          if (occ.contains(cell)) continue;

          final r = cell ~/ cols;
          final c = cell % cols;

          for (var i = 0; i < paths.length; i++) {
            if (paths[i].length >= maxLen + 4) continue;

            final tail = paths[i].first;

            final adjacent =
                (tail ~/ cols - r).abs() + (tail % cols - c).abs() == 1;

            if (!adjacent) continue;
            if (rays[i].contains(cell)) continue;

            var ok = true;

            for (var j = i + 1; j < paths.length; j++) {
              if (rays[j].contains(cell)) {
                ok = false;
                break;
              }
            }

            if (!ok) continue;

            paths[i].insert(0, cell);
            occ.add(cell);
            absorbed = true;
            break;
          }
        }
      }
    }

    // Pass 2: absorb leftovers.
    absorbLeftovers();

    // Pass 3: turn remaining uncovered cells into new arrows.
    for (final s in starts) {
      if (occ.contains(s)) continue;

      final path = <int>[s];
      final seen = <int>{s};

      var bestLen = 0;
      var bestDepth = -1;
      (int, int) bestDir = (0, 0);

      while (path.length < maxLen) {
        final r = path.last ~/ cols;
        final c = path.last % cols;

        int? next;
        (int, int)? nextDir;
        var minN = 99;

        for (final d in dirs) {
          final nr = r + d.$1;
          final nc = c + d.$2;

          if (nr < 0 || nr >= rows || nc < 0 || nc >= cols) {
            continue;
          }

          final id = nr * cols + nc;

          if (!allowed.contains(id)) continue;
          if (occ.contains(id) || seen.contains(id)) continue;

          final n = freeNeighbours(id, seen);

          if (n < minN) {
            minN = n;
            next = id;
            nextDir = d;
          }
        }

        if (next == null || nextDir == null) break;

        path.add(next);
        seen.add(next);

        if (rayClear(next, nextDir, occ, seen)) {
          final depth = rayCells(next, nextDir).length;

          if (depth >= bestDepth) {
            bestDepth = depth;
            bestLen = path.length;
            bestDir = nextDir;
          }
        }
      }

      if (bestLen >= 2) {
        final used = path.sublist(0, bestLen);

        occ.addAll(used);
        paths.add(used);
        rays.add(rayCells(used.last, bestDir));
      }
    }

    // Final absorb for anything left next to the new arrows.
    absorbLeftovers();

    return paths;
  }

  /// Opens a requested level while respecting mode-specific unlock progress.
  void openLevel({required GameMode mode, int? requestedLevel}) {
    // Restore this mode's independent saved progress.
    if (selectedMode.value != mode || isDaily.value) {
      _restoreProgress(mode);
    }

    if (requestedLevel == null) return;

    final unlocked = GameStorage.unlockedLevel(mode.name);

    level.value = requestedLevel.clamp(1, unlocked).toInt();

    loadLevel(startNewSession: true);
  }

  /// Puts today's puzzle on the board.
  void openDailyPuzzle() {
    _stopTimer();

    isDaily.value = true;
    _dailyDay = DailyReward.dayNumber(DateTime.now());
    selectedMode.value = GameMode.normal;
    level.value = DailyPuzzle.levelFor(_dailyDay);

    _track('daily_puzzle_started', parameters: {'level': level.value});
    loadLevel(startNewSession: true);
  }

  // Input
  void onBoardTap(Offset position) {
    if (isWon.value || isGameOver.value) return;

    // Allow arrow taps while paused.
    // Resume the timer only when a valid arrow is selected.
    final wasPaused = isPaused.value;

    Offset scalePoint(Offset point) {
      return Offset(point.dx * boardAspect, point.dy);
    }

    final tap = scalePoint(position);

    var selectedIndex = -1;
    var closestDistance = double.infinity;

    for (var i = 0; i < arrows.length; i++) {
      final arrow = arrows[i];

      if (!arrow.isActive || arrow.isMoving || arrow.isBlocked) {
        continue;
      }

      for (var j = 0; j < arrow.points.length - 1; j++) {
        final distance = _pointToSegmentDistance(
          tap,
          scalePoint(arrow.points[j]),
          scalePoint(arrow.points[j + 1]),
        );

        if (distance < closestDistance) {
          closestDistance = distance;
          selectedIndex = i;
        }
      }
    }

    if (selectedIndex == -1 || closestDistance > 0.6 / _rows) {
      return;
    }

    // A valid arrow was clicked: resume the timer from remaining time.
    if (wasPaused) {
      resumeGame();
    }

    moves.value++;
    clearHint();

    if (_isPathBlocked(selectedIndex)) {
      _animateBlocked(selectedIndex);
    } else {
      final isMaster = arrows[selectedIndex].isMaster;

      VibrationService.tap();
      _animateArrowOut(selectedIndex);

      if (isMaster) unawaited(_masterSweep());
    }
  }

  // Blocked arrow animation
  Future<void> _animateBlocked(int index) async {
    if (index < 0 || index >= arrows.length) return;
    if (isWon.value || isGameOver.value) return;

    final originalArrow = arrows[index];

    if (!originalArrow.isActive ||
        originalArrow.isMoving ||
        originalArrow.isBlocked) {
      return;
    }

    final gen = _generation;
    final points = originalArrow.points;
    final end = points.last;
    final key = identityHashCode(points);

    arrows[index] = originalArrow.copyWith(isBlocked: true);
    _bumping.add(key);
    _startRun();

    try {
      Offset? previous;

      for (var i = points.length - 2; i >= 0; i--) {
        if ((end - points[i]).distance > 0.0001) {
          previous = points[i];
          break;
        }
      }

      if (previous == null) {
        final i = _indexOf(points);
        if (i != -1) {
          arrows[i] = arrows[i].copyWith(isBlocked: false);
        }
        return;
      }

      final dir = end - previous;
      final unit = dir / dir.distance;
      final horizontal = unit.dx.abs() > unit.dy.abs();

      final hit = _rayHitDistance(end, unit, index);
      final gap = 0.35 * (horizontal ? 1 / _cols : 1 / _rows);
      final travel = math.max(0.0, hit - gap);

      bool step(double progress) {
        if (!_alive(gen)) return false;

        final i = _indexOf(points);
        if (i == -1) return false;

        if (!arrows[i].isBlocked) return false;

        arrows[i] = arrows[i].copyWith(
          isBlocked: true,
          bumpTravel: travel,
          bumpProgress: progress,
        );

        return true;
      }

      for (var f = 1; f <= ArrowMotion.bumpForwardFrames; f++) {
        await Future.delayed(ArrowMotion.frameDelay);

        if (!step(ArrowMotion.bumpForward(f))) return;
      }

      if (!_alive(gen)) return;

      // Count the blocked click and apply the configured time penalty.
      if (isTimedChallenge || isSpeedRun) {
        if (!isGameOver.value && !isWon.value) {
          VibrationService.wrongMove();

          wrongClicks.value++;

          final penalty = modeConfig.blockedPenaltySeconds;

          if (penalty > 0) {
            timeLeft.value = math.max(0, timeLeft.value - penalty);
          }

          // Time expiration takes priority over the wrong-click limit.
          if (timeLeft.value <= 0) {
            _timeUp();
          } else if (wrongClicks.value >= modeConfig.maxWrongClicks) {
            _trackLevelFailed('wrong_click_limit');

            isGameOver.value = true;
            message.value =
            '${modeConfig.maxWrongClicks} wrong clicks! Game over.';

            _stopTimer();
          } else {
            message.value =
            'Wrong clicks: ${wrongClicks.value}/'
                '${modeConfig.maxWrongClicks}';
          }
        }
      } else {
        // Normal Mode retains its original lives system.
        lives.value--;
        VibrationService.wrongMove();

        if (lives.value <= 0) {
          _trackLevelFailed('out_of_lives');

          isGameOver.value = true;
          message.value = 'Game over! Restart and try again.';
          _stopTimer();
          VibrationService.gameOver();
        } else {
          message.value = 'Blocked! Try another arrow.';
        }
      }

      for (var f = 1; f <= ArrowMotion.bumpBackFrames; f++) {
        await Future.delayed(ArrowMotion.frameDelay);

        if (!step(ArrowMotion.bumpBack(f))) return;
      }

      if (!_alive(gen)) return;

      final i = _indexOf(points);

      if (i != -1) {
        arrows[i] = arrows[i].copyWith(
          isBlocked: true,
          bumpTravel: 0,
          bumpProgress: 0,
        );
      }
    } finally {
      _bumping.remove(key);

      if (_alive(gen)) {
        final i = _indexOf(points);

        if (i != -1 && arrows[i].isBlocked && !arrows[i].isMoving) {
          arrows[i] = arrows[i].copyWith(bumpTravel: 0, bumpProgress: 0);
        }
      }

      _endRun(gen);

      if (_alive(gen)) _autoReleaseRed();
    }
  }

  // Auto release of blocked arrows
  void _autoReleaseRed() {
    if (isClosed || isWon.value || isGameOver.value) return;

    final candidates = <List<Offset>>[
      for (final a in arrows)
        if (a.isBlocked &&
            !a.isMoving &&
            !_bumping.contains(identityHashCode(a.points)))
          a.points,
    ];

    for (final pts in candidates) {
      final i = _indexOf(pts);
      if (i == -1) continue;

      final a = arrows[i];

      if (!a.isBlocked || a.isMoving) continue;
      if (_isPathBlocked(i)) continue;

      arrows[i] = a.copyWith(isBlocked: false, bumpTravel: 0, bumpProgress: 0);

      unawaited(_animateArrowOut(i));
    }
  }

  double _rayHitDistance(Offset origin, Offset unit, int ignoreIndex) {
    const eps = 1e-6;

    final horizontal = unit.dx.abs() > unit.dy.abs();
    final sign = horizontal ? unit.dx.sign : unit.dy.sign;

    var best = double.infinity;

    for (var i = 0; i < arrows.length; i++) {
      if (i == ignoreIndex || arrows[i].isMoving) continue;

      final pts = arrows[i].points;

      for (var j = 0; j < pts.length - 1; j++) {
        final a = pts[j];
        final b = pts[j + 1];

        final o = horizontal ? origin.dy : origin.dx;
        final lo = horizontal ? math.min(a.dy, b.dy) : math.min(a.dx, b.dx);
        final hi = horizontal ? math.max(a.dy, b.dy) : math.max(a.dx, b.dx);

        if (o < lo - eps || o > hi + eps) continue;

        for (final p in [a, b]) {
          final d = (horizontal ? p.dx - origin.dx : p.dy - origin.dy) * sign;

          if (d > eps && d < best) best = d;
        }
      }
    }

    return best.isFinite ? best : 0.0;
  }

  // Arrow escape animation
  Future<void> _animateArrowOut(int index) async {
    if (index < 0 || index >= arrows.length) return;
    if (isWon.value || isGameOver.value) return;

    final originalArrow = arrows[index];

    if (!originalArrow.isActive ||
        originalArrow.isMoving ||
        originalArrow.isBlocked) {
      return;
    }

    final gen = _generation;
    final points = originalArrow.points;

    arrows[index] = originalArrow.copyWith(isMoving: true, progress: 0);

    _startRun();

    _autoReleaseRed();

    try {
      for (var frame = 1; frame <= ArrowMotion.escapeFrames; frame++) {
        await Future.delayed(ArrowMotion.frameDelay);

        if (!_alive(gen) || isGameOver.value) return;

        final currentIndex = _indexOf(points);
        if (currentIndex == -1) return;

        final progress = ArrowMotion.escape(frame);

        _revealArrowDotsProgress(originalArrow, progress);

        arrows[currentIndex] = arrows[currentIndex].copyWith(
          isMoving: true,
          progress: progress,
        );
      }

      if (!_alive(gen) || isGameOver.value) return;

      final finalIndex = _indexOf(points);
      if (finalIndex == -1) return;

      _revealArrowDots(originalArrow);

      arrows.removeAt(finalIndex);

      if (!_alive(gen) || isGameOver.value) return;

      if (arrows.isEmpty) {
        _stopTimer();
        _track(
          'level_completed',
          parameters: {
            'level': level.value,
            'mode': selectedMode.value.name,
            'moves': moves.value,
            'stars': resultStars,
            'wrong_clicks': wrongClicks.value,
          },
        );

        visibleDotCells.addAll(maskCells);

        isWon.value = true;
        unawaited(_recordPlay());
        _payLevelReward();

        if (!isDaily.value) {
          // Update completion statistics without counting replays twice.
          levelsCompleted.value = math.max(levelsCompleted.value, level.value);

          // Save this level's best star rating for the active mode.
          unawaited(
            GameStorage.saveLevelStars(
              mode: selectedMode.value.name,
              level: level.value,
              stars: resultStars,
            ),
          );

          unawaited(_saveProgress(completedLevel: true));
        }

        VibrationService.levelComplete();
        message.value = 'Level complete!';
      } else {
        final left = arrows.where((arrow) => !arrow.isMoving).length;
        message.value = 'Great! $left arrows remaining.';
        _autoReleaseRed();
      }
    } finally {
      _endRun(gen);
    }
  }

  // Geometry helpers
  bool _isPathBlocked(int index) {
    final points = arrows[index].points;
    if (points.length < 2) return true;

    final end = points.last;

    Offset? previous;

    for (var i = points.length - 2; i >= 0; i--) {
      if ((end - points[i]).distance > 0.0001) {
        previous = points[i];
        break;
      }
    }

    if (previous == null) return true;

    final direction = end - previous;
    final length = direction.distance;

    if (length == 0) return true;

    final unit = Offset(direction.dx / length, direction.dy / length);
    final exitPoint = end + unit * 2.0;

    for (var i = 0; i < arrows.length; i++) {
      if (i == index || arrows[i].isMoving) continue;

      for (var j = 0; j < arrows[i].points.length - 1; j++) {
        if (_segmentsIntersect(
          end,
          exitPoint,
          arrows[i].points[j],
          arrows[i].points[j + 1],
        )) {
          return true;
        }
      }
    }

    return false;
  }

  double _pointToSegmentDistance(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final ap = p - a;

    final lengthSquared = ab.dx * ab.dx + ab.dy * ab.dy;

    if (lengthSquared == 0) return (p - a).distance;

    final t = ((ap.dx * ab.dx + ap.dy * ab.dy) / lengthSquared).clamp(0.0, 1.0);

    final nearest = Offset(a.dx + ab.dx * t, a.dy + ab.dy * t);

    return (p - nearest).distance;
  }

  bool _segmentsIntersect(Offset a, Offset b, Offset c, Offset d) {
    const epsilon = 1e-9;

    double cross(Offset p, Offset q, Offset r) {
      return (q.dx - p.dx) * (r.dy - p.dy) - (q.dy - p.dy) * (r.dx - p.dx);
    }

    bool onSegment(Offset p, Offset q, Offset r) {
      return q.dx >= math.min(p.dx, r.dx) - epsilon &&
          q.dx <= math.max(p.dx, r.dx) + epsilon &&
          q.dy >= math.min(p.dy, r.dy) - epsilon &&
          q.dy <= math.max(p.dy, r.dy) + epsilon;
    }

    final o1 = cross(a, b, c);
    final o2 = cross(a, b, d);
    final o3 = cross(c, d, a);
    final o4 = cross(c, d, b);

    if (((o1 > epsilon && o2 < -epsilon) || (o1 < -epsilon && o2 > epsilon)) &&
        ((o3 > epsilon && o4 < -epsilon) || (o3 < -epsilon && o4 > epsilon))) {
      return true;
    }

    if (o1.abs() <= epsilon && onSegment(a, c, b)) return true;
    if (o2.abs() <= epsilon && onSegment(a, d, b)) return true;
    if (o3.abs() <= epsilon && onSegment(c, a, d)) return true;
    if (o4.abs() <= epsilon && onSegment(c, b, d)) return true;

    return false;
  }

  // Level controls
  void restartLevel() {
    _track(
      'level_restarted',
      parameters: {'level': level.value, 'mode': selectedMode.value.name},
    );
    if (isSpeedRun) {
      // Preserve the level where the player lost.
      _stopTimer();

      isGameOver.value = false;
      isWon.value = false;
      isAnimating.value = false;

      // Start the retry with a fresh wrong-click count.
      wrongClicks.value = 0;

      // Same design, new arrow layout.
      loadLevel(newLayout: true);
      return;
    }

    // Normal and Timed Challenge: same design, new arrow layout.
    loadLevel(newLayout: true);
  }

  void nextLevel() {
    if (!isWon.value || isDaily.value) return;

    if (isGameOver.value || (isSpeedRun && timeLeft.value <= 0)) {
      return;
    }

    level.value++;
    loadLevel();

    // Persist this mode's current level.
    unawaited(_saveProgress());
  }

  /// Continue the current level after the player earns a rewarded ad.
  /// Works in every mode:
  ///  - Normal: restores continue_lives hearts (Remote Config, default 2).
  ///  - Timed Challenge / Speed Run, time up: gives back a fraction of the
  ///    FULL timer (Remote Config ad_continue_time_fraction, default 0.5 =
  ///    half of the full time).
  ///  - Timed Challenge / Speed Run, wrong-click limit: resets wrong clicks.
  void continueAfterRewardedAd() {
    // Do not grant a continue if ads were disabled remotely.
    // Do not grant a continue if the continue ad switch is off.
    if (!canShowRewardedForContinue) return;
    // Only revive a game that has actually ended.
    if (!isGameOver.value || isWon.value) return;

    _stopTimer();
    _generation++; // cancel any animation still running

    _running = 0;
    _bumping.clear();

    // Arrows may be stuck mid-animation (blocked or moving). Reset them
    // so the player can tap them again.
    for (var i = 0; i < arrows.length; i++) {
      final a = arrows[i];
      if (a.isBlocked || a.isMoving) {
        arrows[i] = a.copyWith(
          isBlocked: false,
          isMoving: false,
          progress: 0,
          bumpTravel: 0,
          bumpProgress: 0,
        );
      }
    }

    isGameOver.value = false;
    isWon.value = false;
    isAnimating.value = false;
    isPaused.value = false;

    if (timedMode) {
      final wasTimeUp = timeLeft.value <= 0;

      // Fresh wrong-click allowance in both cases.
      wrongClicks.value = 0;

      if (wasTimeUp) {
        // Fraction of the FULL timer (default half), at least 1 second.
        final bonus = math.max(
          1,
          (totalTime.value * _rc.adContinueTimeFraction).round(),
        );

        timeLeft.value = bonus;
        message.value = 'Continue playing! +$bonus seconds.';
      } else {
        message.value = 'Continue playing! Wrong clicks reset.';
      }

      _startTimer();
    } else {
      final restored = math.max(1, _rc.continueLives);

      lives.value = restored;
      message.value = 'Continue playing! $restored hearts restored.';
    }

    // Keep the current board; do not call loadLevel().
    VibrationService.success();
    _track(
      'rewarded_ad_continue',
      parameters: {
        'level': level.value,
        'mode': selectedMode.value.name,
        'continue_type': timedMode ? 'timed' : 'lives',
      },
    );
  }

  /// Called after a rewarded ad finishes on the win screen. The first ad
  /// doubles the reward (once per win), later ads pay a few coins each.
  void claimBonusCoins() {
    // Do not grant ad-multiplier coins if ads were disabled remotely.
    // Do not grant ad-multiplier coins if the bonus ad switch is off.
    if (!canShowRewardedForBonus) return;

    if (!isWon.value || !_rewardPaid) return;
    if (earnedCoins.value <= 0) return;

    final extra = CoinRules.adCoins(
      earned: earnedCoins.value,
      doubled: bonusClaimed.value,
    );
    if (extra <= 0) return;

    bonusClaimed.value = true;
    earnedCoins.value += extra;
    _track(
      'bonus_coins_claimed',
      parameters: {
        'amount': extra,
        'level': level.value,
        'mode': selectedMode.value.name,
      },
    );
    unawaited(GameStorage.addCoins(extra));
    coinBalance.value = GameStorage.totalCoins();
    VibrationService.success();
  }
}
