import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import 'package:get/get.dart';
import 'package:showcaseview/showcaseview.dart';

import '../../constants/app_font_size.dart';
import '../../controller/game_controller.dart';
import '../../modes/game_mode.dart';
import '../../painter/animated_dot_grid.dart';
import '../../painter/grid_lines_painter.dart';
import '../../painter/arrow_painter.dart';
import '../../storage/game_storage.dart';
import '../../storage/settings_storage.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/reminder_offer.dart';
import '../../services/ads/ad_config.dart';
import '../../services/ads/interstitial_ad_service.dart';
import '../../services/ads/rewarded_ad_service.dart';
import '../../services/remote_config_service.dart';
import '../../services/vibration_service.dart';

// import '../level/level_design.dart';
import '../result/result_dialog.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with TickerProviderStateMixin {
  // ---------------------------------------------------------------------------
  // THEME  (same palette as the intro + level screens)
  // ---------------------------------------------------------------------------

  static const Color _darkBg = Color(0xFF07080F);
  static const Color _darkSurface = Color(0xFF12141F);
  static const Color _darkTextPrimary = Color(0xFFF7F7FC);
  static const Color _darkTextSecondary = Color(0xFF8E92AB);

  static const Color _lightBg = Color(0xFFF4F5FA);
  static const Color _lightSurface = Color(0xFFFFFFFF);
  static const Color _lightTextPrimary = Color(0xFF14162A);
  static const Color _lightTextSecondary = Color(0xFF6F7390);

  static const Color _gold = Color(0xFFFFC857);

  /// Board themes are dark boards, so an equipped one draws in dark mode.
  Color? _boardColor;
  Map<String, dynamic>? _arrowTheme;

  void _loadThemes() {
    final board = GameStorage.equippedTheme('board')?['background'];
    _boardColor = board is int ? Color(board) : null;
    _arrowTheme = GameStorage.equippedTheme('arrow');
  }

  Color? get _themeArrowColor {
    final value = _arrowTheme?[_isDark ? 'color' : 'deep'];
    return value is int ? Color(value) : null;
  }

  bool get _isDark =>
      _boardColor != null || Theme.of(context).brightness == Brightness.dark;

  Color get _bg => _boardColor ?? (_isDark ? _darkBg : _lightBg);

  Color get _surface => _isDark ? _darkSurface : _lightSurface;

  Color get _textPrimary => _isDark ? _darkTextPrimary : _lightTextPrimary;

  Color get _textSecondary =>
      _isDark ? _darkTextSecondary : _lightTextSecondary;

  Color get _hairline => _isDark
      ? Colors.white.withValues(alpha: 0.06)
      : Colors.black.withValues(alpha: 0.07);

  // Surface used for chips / bars (same as intro "glass").
  Color get _glass => _surface.withValues(alpha: _isDark ? 0.40 : 0.60);

  Color get _glassBorder => _hairline;

  // Mode colors (identical to intro / level screens).
  Color get _modeColor {
    switch (_mode) {
      case GameMode.timedChallenge:
        return const Color(0xFFFFB34F);
      case GameMode.speedRun:
        return const Color(0xFF35D68A);
      default:
        return const Color(0xFF8175FF);
    }
  }

  Color get _modeDeep {
    switch (_mode) {
      case GameMode.timedChallenge:
        return const Color(0xFFD9681C);
      case GameMode.speedRun:
        return const Color(0xFF0C7F52);
      default:
        return const Color(0xFF4B3FD1);
    }
  }

  Color get _violet => const Color(0xFF7B61FF);

  Color get _red => const Color(0xFFFF4D5E);

  // ---------------------------------------------------------------------------
  // STATE
  // ---------------------------------------------------------------------------

  late final AnimationController _entranceController;
  late final Animation<double> _topAnim;
  late final Animation<double> _statusAnim;
  late final Animation<double> _boardAnim;
  late final Animation<double> _bottomAnim;
  late final AnimationController _hintController;
  Worker? _hintWorker;

  // Showcase keys
  final GlobalKey _kRestart = GlobalKey();
  final GlobalKey _kStatus = GlobalKey();
  final GlobalKey _kHint = GlobalKey();
  final GlobalKey _kGrid = GlobalKey();
  final GlobalKey _kZoom = GlobalKey();

  bool _pausedByShowcase = false;

  late final AnimationController _shakeController;
  late final AnimationController _drawController;
  late final AnimationController _ambientController;
  // Shared app-wide ad instances: preloaded ads survive leaving this screen.
  final InterstitialAdService _interstitialAdService =
      InterstitialAdService.instance;

  /// Timed Challenge + Speed Run use the timer unit, Normal the standard one
  /// (hint / restart / continue).
  RewardedAdService get _rewardedAdService => RewardedAdService.of(
    (_mode == GameMode.timedChallenge || _mode == GameMode.speedRun)
        ? RewardedPlacement.timer
        : RewardedPlacement.standard,
  );

  /// Coin multiplier after a win (all modes) uses its own unit.
  RewardedAdService get _bonusAdService =>
      RewardedAdService.of(RewardedPlacement.bonus);

  late int _prevWrongClicks;

  // Show an interstitial every N levels (N comes from Firebase Remote Config,
  // key: interstitial_every_levels, default 5).
  int get _adEveryLevels =>
      RemoteConfigService.instance.interstitialEveryLevels;

  Worker? _livesWorker;
  int _prevLives = -1;

  Worker? _wrongClicksWorker;

  Worker? _arrowsWorker;
  Worker? _masterWorker;
  int _prevArrows = -1;

  late GameMode _mode;
  bool _daily = false;
  int? _requestedLevel;

  // Restart icon spin (each tap = one full counter-clockwise turn).
  double _restartTurns = 0;

  // Action pop + combo
  _ActionPop? _pop;
  int _popId = 0;

  // New combo banner (top) + coin burst (center)
  _ComboMsg? _comboMsg;
  _CoinBurstData? _coinBurst;
  int _fxId = 0;

  int _combo = 0;
  DateTime? _lastClear;
  DateTime? _pendingTapTime;
  static const Duration _comboWindow = Duration(milliseconds: 900);
  Timer? _comboTimer;
  DateTime? _milestoneUntil;
  static const Duration _milestoneTime = Duration(milliseconds: 900);

  // Zoom
  static const double _minZoom = 1.0;
  static const double _maxZoom = 4.0;

  final TransformationController _tc = TransformationController();
  late final AnimationController _zoomController;
  Animation<Matrix4>? _zoomAnim;
  Size _boardSize = Size.zero;

  // Grid toggle
  late bool _showGrid = GameStorage.loadShowGrid();

  Animation<double> _interval(
    double a,
    double b, [
    Curve c = Curves.easeOutCubic,
  ]) => CurvedAnimation(
    parent: _entranceController,
    curve: Interval(a, b, curve: c),
  );

  Widget _enter(
    Animation<double> a,
    Widget child, {
    double dy = 0,
    double scale = 1,
    double blur = 0,
  }) {
    return AnimatedBuilder(
      animation: a,
      child: child,
      builder: (_, child) {
        final v = a.value;
        final t = v.clamp(0.0, 1.0);
        final sigma = blur * (1 - t);

        return ImageFiltered(
          // Keeps the widget tree identical, so no state is lost when blur ends.
          enabled: sigma > 0.05,
          imageFilter: ui.ImageFilter.blur(
            sigmaX: sigma,
            sigmaY: sigma,
            tileMode: TileMode.decal,
          ),
          child: Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, (1 - v) * dy),
              child: Transform.scale(
                scale: scale + (1 - scale) * v,
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }

  void _readArguments() {
    final args = Get.arguments;

    String? modeName;
    int? requestedLevel;

    if (args is Map) {
      modeName = args['mode']?.toString();
      _daily = args['daily'] == true;

      final value = args['level'];
      if (value is num && value.toInt() > 0) {
        requestedLevel = value.toInt();
      }
    }

    var mode = GameMode.normal;

    for (final candidate in GameMode.values) {
      if (candidate.name == modeName) {
        mode = candidate;
        break;
      }
    }

    _mode = mode;
    _requestedLevel = requestedLevel;
  }

  void _playEntrance() {
    if (mounted) {
      _entranceController.forward(from: 0);
      _drawController.forward(from: 0);
    }
  }

  // ---------------------------------------------------------------------------
  // SHOWCASE (first launch only)
  // ---------------------------------------------------------------------------

  void _finishShowcase() {
    SettingsStorage.setGameShowcaseCompleted(true);

    if (_pausedByShowcase) {
      _pausedByShowcase = false;
      if (mounted) {
        final c = Get.find<GameController>();
        if (!c.isGameOver.value && !c.isWon.value) c.resumeGame();
      }
    }
  }

  void _maybeStartShowcase(GameController c) {
    if (SettingsStorage.isGameShowcaseCompleted()) return;

    // Wait for the entrance animation to finish so targets are in place.
    Future.delayed(const Duration(milliseconds: 900), () {
      if (!mounted) return;

      if (c.timedMode && !c.isPaused.value && !c.isGameOver.value) {
        c.pauseGame();
        _pausedByShowcase = true;
      }

      ShowcaseView.get().startShowCase([
        _kRestart,
        _kStatus,
        _kHint,
        _kGrid,
        _kZoom,
      ]);
    });
  }

  Widget _sc({
    required GlobalKey k,
    required String title,
    required String desc,
    required Widget child,
    bool circle = false,
    double radius = 20,
    bool last = false, // last step shows "Got it" instead of "Next"
    TooltipPosition? position,
  }) {
    // Text on the filled button: white on dark mode colors, dark on light ones.
    final onMode = _modeDeep.computeLuminance() > 0.5
        ? const Color(0xFF14162A)
        : Colors.white;

    return Showcase(
      key: k,
      title: title,
      description: desc,
      tooltipPosition: position,

      // Highlight shape around the target
      targetShapeBorder: circle
          ? const CircleBorder()
          : RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
      targetPadding: const EdgeInsets.all(4),

      // Dimmed backdrop (works in both themes)
      overlayColor: _isDark ? Colors.black : const Color(0xFF14162A),
      overlayOpacity: _isDark ? 0.78 : 0.62,

      // Tooltip card (the arrow takes this color too)
      tooltipBackgroundColor: _surface,
      tooltipBorderRadius: BorderRadius.circular(18),
      tooltipPadding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      textColor: _textPrimary,
      titleTextStyle: TextStyle(
        color: _textPrimary,
        fontSize: _fs(AppFontSize.xl),
        fontWeight: FontWeight.w900,
        letterSpacing: -0.2,
      ),
      descTextStyle: TextStyle(
        color: _textSecondary,
        fontSize: _fs(AppFontSize.md),
        height: 1.35,
        fontWeight: FontWeight.w600,
      ),

      // Buttons
      tooltipActions: [
        if (!last)
          TooltipActionButton(
            type: TooltipDefaultActionType.skip,
            name: 'skip'.tr,
            backgroundColor: _isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.06),
            textStyle: TextStyle(
              color: _textSecondary,
              fontSize: _fs(12.5),
              fontWeight: FontWeight.w800,
            ),
            borderRadius: BorderRadius.circular(12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          ),
        TooltipActionButton(
          type: TooltipDefaultActionType.next,
          name: last ? 'got_it'.tr : 'next'.tr,
          backgroundColor: _modeColor,
          textStyle: TextStyle(
            color: onMode,
            fontSize: _fs(12.5),
            fontWeight: FontWeight.w900,
          ),
          borderRadius: BorderRadius.circular(12),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        ),
      ],
      tooltipActionConfig: const TooltipActionConfig(
        alignment: MainAxisAlignment.end,
        gapBetweenContentAndAction: 12,
        actionGap: 8,
      ),

      child: child,
    );
  }

  // ---------------------------------------------------------------------------
  // ACTION POP / COMBO
  // ---------------------------------------------------------------------------

  void _showPop({
    required IconData icon,
    String? emoji,
    required Color color,
    required String big,
    String? label,
    bool compact = false,
  }) {
    setState(() {
      _pop = _ActionPop(
        id: ++_popId,
        icon: icon,
        emoji: emoji,
        color: color,
        big: big,
        label: label,
        compact: compact,
      );
    });
  }

  // Shows the combo now, or after the milestone toast has finished.
  void _showComboWhenFree() {
    final until = _milestoneUntil;
    final wait = until == null
        ? Duration.zero
        : until.difference(DateTime.now());

    if (wait <= Duration.zero) {
      _showComboPop(_combo);
      return;
    }

    _comboTimer?.cancel();
    _comboTimer = Timer(wait, () {
      if (!mounted) return;
      _showComboPop(_combo);
    });
  }

  void _resetCombo() {
    _comboTimer?.cancel();
    _comboTimer = null;
    _combo = 0;
    _lastClear = null;
    _pendingTapTime = null;
    _milestoneUntil = null;
  }

  void _registerClear(GameController c, int before, int after) {
    final now = _pendingTapTime ?? DateTime.now();
    _pendingTapTime = null;

    if (_lastClear == null || now.difference(_lastClear!) > _comboWindow) {
      _combo = 0;
    }

    _combo++;
    _lastClear = now;

    _comboTimer?.cancel();

    // Last arrow: the result dialog takes over.
    if (after <= 0) {
      final streak = _combo;
      _combo = 0;
      _lastClear = null;
      c.addComboCoins(streak); // pays into the level reward
      return;
    }

    // Milestones show immediately.
    final total = math.max(c.totalArrows.value, before);
    if (total > 0) {
      final doneBefore = (total - before) / total;
      final doneAfter = (total - after) / total;

      if (doneBefore < 0.5 && doneAfter >= 0.5) {
        _showPop(
          icon: Icons.flag_rounded,
          emoji: '🚩',
          color: const Color(0xFF1ED6C3),
          big: 'pop_halfway'.tr,
          label: 'pop_halfway_label'.tr,
        );
        _milestoneUntil = DateTime.now().add(_milestoneTime);
      } else if (doneBefore < 0.8 && doneAfter >= 0.8) {
        _showPop(
          icon: Icons.rocket_launch_rounded,
          emoji: '🚀',
          color: _violet,
          big: 'pop_almost'.tr,
          label: 'pop_left'.trParams({'count': '$after'}),
        );
        _milestoneUntil = DateTime.now().add(_milestoneTime);
      }
    }

    // Every clear restarts the wait. One message for the whole streak,
    // shown after the player stops clearing.
    _comboTimer = Timer(_comboWindow, () {
      if (!mounted || _combo < 1) return;
      _showComboWhenFree();
    });
  }

  void _showComboPop(int streak) {
    if (!mounted || streak < 1) return;

    final String emoji;
    final Color color;
    final String title;

    if (streak >= 10) {
      emoji = '🏆';
      color = const Color(0xFFFFB300);
      title = 'combo_incredible';
    } else if (streak >= 7) {
      emoji = '🤩';
      color = const Color(0xFFFF4DA6);
      title = 'combo_brilliant';
    } else if (streak >= 5) {
      emoji = '🔥';
      color = const Color(0xFFFF7A1A);
      title = 'combo_awesome';
    } else if (streak >= 4) {
      emoji = '⚡';
      color = _violet;
      title = 'combo_excellent';
    } else if (streak >= 3) {
      emoji = '👍';
      color = const Color(0xFF1ED6C3);
      title = 'combo_great';
    } else if (streak >= 2) {
      emoji = '👍';
      color = const Color(0xFF1ED6C3);
      title = 'combo_cool';
    } else {
      return;
    }

    final c = Get.find<GameController>();
    final coins = c.addComboCoins(streak); // 0 when the level is a replay

    setState(() {
      _comboMsg = _ComboMsg(
        id: ++_fxId,
        emoji: emoji,
        color: color,
        title: title,
        streak: streak,
      );
      _coinBurst = coins > 0 ? _CoinBurstData(id: ++_fxId, coins: coins) : null;
    });

    // Streak finished, start fresh.
    _combo = 0;
    _lastClear = null;
  }

  /// Compares the current arrow count with the last one seen. Called from the
  /// list worker, after every tap, and from the arrow layer, so a clear is
  /// caught however the controller removes the arrow. Deduped by _prevArrows.
  void _syncArrows(GameController c) {
    if (!mounted) return;

    final now = c.arrows.length;
    final prev = _prevArrows;
    _prevArrows = now;

    if (prev > 0 && now < prev) {
      _registerClear(c, prev, now);
    }
  }

  bool _leavingLevel = false;

  /// Three wins in, the player knows the game: offer the daily reminder before
  /// the next level loads (and before any timer starts).
  Future<void> _offerReminderThenNext(GameController c) async {
    if (_leavingLevel) return;
    _leavingLevel = true;

    // Not on a level that is followed by an interstitial.
    final adFollows =
        _adEveryLevels > 0 && c.level.value % _adEveryLevels == 0;
    if (c.level.value >= 3 && !adFollows) {
      await offerReminder(context, source: 'level_win');
    }

    _leavingLevel = false;
    if (mounted) _goNextLevel(c);
  }

  void _goNextLevel(GameController c) {
    // Level the player just finished.
    final finished = c.level.value;

    void proceed() {
      if (!mounted) return;
      _resetZoom();
      _resetCombo();
      _prevArrows = -1; // level load is not a clear
      setState(() {
        _pop = null;
        _comboMsg = null;
        _coinBurst = null;
      });
      c.nextLevel();
      _playEntrance();
    }

    // Ad every N levels (N from Remote Config), only when ads are enabled
    // (never after level 1 unless N is 1).
    if (c.canShowInterstitialAfterLevel &&
        _adEveryLevels > 0 &&
        finished % _adEveryLevels == 0) {
      _interstitialAdService.show(onDone: proceed);
    } else {
      proceed();
    }
  }

  void _restartLevel(GameController c) {
    _tapFeedback();
    _resetZoom();
    _resetCombo();
    _prevArrows = -1; // level reload is not a clear
    if (mounted) {
      setState(() {
        _pop = null;
        _comboMsg = null;
        _coinBurst = null;
      });
    }
    c.restartLevel();
    _playEntrance();
  }

  void _handleBoardTap(
    GameController c,
    Offset position, {
    required bool won,
    required bool over,
  }) {
    if (won || over) return;

    SettingsStorage.playSystemTapSound();

    final before = c.arrows.length;
    _pendingTapTime = DateTime.now();

    c.onBoardTap(position);

    if (c.arrows.length < before) {
      VibrationService.success();
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => _syncArrows(c));
  }

  void _onHint(GameController c) {
    if (c.isWon.value || c.isGameOver.value) return;

    // Free (ads off) or has hints: use one.
    if (c.hintsFree || c.hintsRemaining.value > 0) {
      _tapFeedback();

      if (c.showHint()) {
        _showPop(
          icon: Icons.lightbulb_rounded,
          color: const Color(0xFFFFB300),
          big: 'pop_hint'.tr,
          compact: true,
        );
      }
      return;
    }

    // Ads on, no hints left: pay with coins or watch a rewarded ad.
    if (c.canBuyHint) {
      _tapFeedback();
      _offerHint(c);
    } else {
      _watchAdForHint(c);
    }
  }

  Future<void> _offerHint(GameController c) async {
    c.pauseGame();

    final useCoins = await Get.dialog<bool>(
      Builder(
        builder: (context) => AppDialog(
          icon: Icons.lightbulb_rounded,
          color: const Color(0xFFFFB300),
          title: 'hint'.tr,
          message: 'showcase_hint_desc'.tr,
          actions: [
            Row(
              children: [
                Expanded(
                  child: AppDialog.secondary(
                    context: context,
                    icon: Icons.play_circle_rounded,
                    label: 'hint_watch_ad'.tr,
                    onPressed: () => Get.back(result: false),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: AppDialog.primary(
                    icon: Icons.monetization_on_rounded,
                    label: 'hint_use_coins'.trParams({
                      'count': '${c.hintCoinPrice}',
                    }),
                    onPressed: () => Get.back(result: true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    if (!mounted) return;
    c.resumeGame();

    if (useCoins == true) {
      if (c.buyHint()) {
        _showPop(
          icon: Icons.lightbulb_rounded,
          color: const Color(0xFFFFB300),
          big: 'pop_hint'.tr,
          compact: true,
        );
      }
    } else if (useCoins == false) {
      _watchAdForHint(c);
    }
  }

  // Tap sound (respects the "System Tap Sound" setting) + vibration.
  void _tapFeedback() {
    SettingsStorage.playSystemTapSound();
    VibrationService.tap();
  }

  void _exit(GameController c) {
    _tapFeedback();
    c.pauseTimer();

    Get.back();
  }

  // ---------------------------------------------------------------------------
  // ZOOM / GRID
  // ---------------------------------------------------------------------------

  void _onZoomTick() {
    final animation = _zoomAnim;
    if (animation != null && mounted) {
      _tc.value = animation.value;
    }
  }

  void _animateTo(Matrix4 target) {
    _zoomController.stop();

    _zoomAnim = Matrix4Tween(begin: _tc.value.clone(), end: target.clone())
        .animate(
          CurvedAnimation(
            parent: _zoomController,
            curve: Curves.easeInOutCubic,
          ),
        );

    _zoomController.duration = const Duration(milliseconds: 450);
    _zoomController.forward(from: 0);
  }

  void _zoomBy(double factor) {
    if (_boardSize.isEmpty) return;

    _tapFeedback();

    final current = _tc.value.getMaxScaleOnAxis();
    final target = (current * factor).clamp(_minZoom, _maxZoom).toDouble();

    if ((target - current).abs() < 0.001) return;

    if (target <= _minZoom + 0.001) {
      _animateTo(Matrix4.identity());
      return;
    }

    final applied = target / current;

    final focal = _tc.toScene(
      Offset(_boardSize.width / 2, _boardSize.height / 2),
    );

    final matrix = _tc.value.clone()
      ..translateByDouble(focal.dx, focal.dy, 0, 1)
      ..scaleByDouble(applied, applied, applied, 1)
      ..translateByDouble(-focal.dx, -focal.dy, 0, 1);

    final scale = matrix.getMaxScaleOnAxis();

    final translation = matrix.getTranslation();

    final tx = translation.x
        .clamp(_boardSize.width * (1 - scale), 0.0)
        .toDouble();

    final ty = translation.y
        .clamp(_boardSize.height * (1 - scale), 0.0)
        .toDouble();

    matrix.setTranslationRaw(tx, ty, 0);

    _animateTo(matrix);
  }

  void _zoomIn() => _zoomBy(1.4);

  void _zoomOut() => _zoomBy(1 / 1.4);

  void _resetZoom() {
    _animateTo(Matrix4.identity());
  }

  void _toggleGrid() {
    _tapFeedback();

    final next = !_showGrid;
    setState(() => _showGrid = next);

    GameStorage.saveShowGrid(next);
  }

  void _watchRewardedAd(GameController c) {
    if (!mounted || !c.isGameOver.value || c.isWon.value) return;

    _tapFeedback();

    _rewardedAdService.showAd(
      onRewardEarned: () {
        if (!mounted) return;
        c.continueAfterRewardedAd();
      },
      onUnavailable: () {
        if (!mounted) return;
        Get.snackbar(
          'ad_not_ready'.tr,
          'ad_not_ready_message'.tr,
          snackPosition: SnackPosition.TOP,
          duration: const Duration(seconds: 3),
        );
      },
      onClosedWithoutReward: () {},
    );
  }

  void _onRestartTap(GameController c) {
    // Has restarts: use one and restart.
    if (c.consumeRestart()) {
      setState(() => _restartTurns -= 1);
      _restartLevel(c);
      return;
    }

    // No restarts left: offer the rewarded ad.
    // _onRestartTap
    if (!c.canShowRewardedForRestart) {
      Get.snackbar(
        'no_restarts_left'.tr,
        'no_restarts_message'.tr,
        snackPosition: SnackPosition.TOP,
        duration: const Duration(seconds: 2),
      );
      return;
    }
    _watchAdForRestart(c);
  }

  void _watchAdForRestart(GameController c) {
    if (!mounted) return;

    // Pause the countdown during the ad, but only if the player hadn't paused it.
    final pausedByAd = c.timedMode && !c.isPaused.value && !c.isGameOver.value;
    if (pausedByAd) c.pauseGame();

    void resumeIfNeeded() {
      if (pausedByAd && mounted && !c.isGameOver.value) c.resumeGame();
    }

    _tapFeedback();

    _rewardedAdService.showAd(
      onRewardEarned: () {
        if (!mounted) return;
        c.grantRestartsFromAd(); // + restartsPerAd restarts (Remote Config)

        // Use one of the new restarts right away.
        // restartLevel() reloads the level, which restarts the timer itself.
        if (c.consumeRestart()) {
          setState(() => _restartTurns -= 1);
          _restartLevel(c);
        } else {
          resumeIfNeeded();
        }
      },
      onUnavailable: () {
        resumeIfNeeded();
        if (!mounted) return;
        Get.snackbar(
          'ad_not_ready'.tr,
          'ad_not_ready_message'.tr,
          snackPosition: SnackPosition.TOP,
          duration: const Duration(seconds: 3),
        );
      },
      onClosedWithoutReward: resumeIfNeeded,
    );
  }

  void _watchAdForHint(GameController c) {
    if (!mounted) return;

    // Pause the countdown during the ad, but only if the player hadn't paused it.
    final pausedByAd = c.timedMode && !c.isPaused.value;
    if (pausedByAd) c.pauseGame();

    void resumeIfNeeded() {
      if (pausedByAd && mounted) c.resumeGame();
    }

    _tapFeedback();

    _rewardedAdService.showAd(
      onRewardEarned: () {
        if (!mounted) return;
        c.grantHintFromAd(); // + hintsPerAd hints (Remote Config)
        resumeIfNeeded();
      },
      onUnavailable: () {
        resumeIfNeeded();
        if (!mounted) return;
        Get.snackbar(
          'ad_not_ready'.tr,
          'ad_not_ready_message'.tr,
          snackPosition: SnackPosition.TOP,
          duration: const Duration(seconds: 3),
        );
      },
      onClosedWithoutReward: resumeIfNeeded,
    );
  }

  void _watchAdForBonus(GameController c) {
    if (!mounted || !c.isWon.value) return;

    _tapFeedback();

    _bonusAdService.showAd(
      onRewardEarned: () {
        if (!mounted) return;
        c.claimBonusCoins();
      },
      onUnavailable: () {
        if (!mounted) return;
        Get.snackbar(
          'ad_not_ready'.tr,
          'ad_not_ready_message'.tr,
          snackPosition: SnackPosition.TOP,
          duration: const Duration(seconds: 3),
        );
      },
      onClosedWithoutReward: () {},
    );
  }

  @override
  void initState() {
    super.initState();
    _readArguments(); // sets _mode, which picks the rewarded unit
    _loadThemes();

    // Only preloads if nothing is cached already (no duplicate requests).
    final c0 = Get.find<GameController>();
    if (c0.canShowRewardedForHint ||
        c0.canShowRewardedForRestart ||
        c0.canShowRewardedForContinue) {
      _rewardedAdService.loadAd();
    }
    if (c0.canShowRewardedForBonus) _bonusAdService.loadAd();
    if (c0.canShowInterstitialAfterLevel) _interstitialAdService.loadAd();

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
    );

    const unlockCurve = Cubic(0.16, 1.0, 0.3, 1.0); // fast start, long soft settle

    _topAnim    = _interval(0.00, 0.70, unlockCurve);
    _statusAnim = _interval(0.08, 0.78, unlockCurve);
    _boardAnim  = _interval(0.14, 0.88, unlockCurve);
    _bottomAnim = _interval(0.22, 1.00, unlockCurve);

    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );

    _drawController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    )..repeat(reverse: true);

    _zoomController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 160),
    )..addListener(_onZoomTick);

    _hintController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    );
    ShowcaseView.register(
      onFinish: _finishShowcase,
      onDismiss: (_) => _finishShowcase(),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final c = Get.find<GameController>();

      if (_daily) {
        c.openDailyPuzzle();
      } else {
        c.openLevel(mode: _mode, requestedLevel: _requestedLevel);
      }

      // Detect cleared arrows from the list itself (the controller removes
      // arrows after their exit animation, not inside onBoardTap).
      _prevArrows = c.arrows.length;
      _arrowsWorker = ever(c.arrows, (_) => _syncArrows(c));

      _masterWorker = ever<int>(c.masterBonusEvent, (_) {
        if (!mounted) return;
        _showPop(
          icon: Icons.auto_awesome_rounded,
          emoji: '👑',
          color: const Color(0xFFFFB300),
          big: 'pop_master'.tr,
          label: 'pop_bonus_clears'.trParams({
            'count': '${c.lastMasterBonusCount}',
          }),
        );
      });

      void syncHintAnim() {
        if (c.hintArrow.value != null) {
          if (!_hintController.isAnimating) {
            _hintController.repeat();
          }
        } else {
          _hintController.stop();
          _hintController.value = 0;
        }
      }

      _hintWorker = ever(c.hintArrow, (_) => syncHintAnim());
      syncHintAnim();

      _prevLives = c.lives.value;
      _livesWorker = ever<int>(c.lives, (v) {
        if (v < _prevLives) {
          VibrationService.wrongMove();
          _resetCombo();

          if (mounted) {
            _shakeController.forward(from: 0);
            _showPop(
              icon: Icons.heart_broken_rounded,
              emoji: '💔',
              color: _red,
              big: 'pop_oops'.tr,
              label: 'pop_wrong_move'.tr,
              compact: true,
            );
          }
        }

        _prevLives = v;
      });

      _prevWrongClicks = c.wrongClicks.value;

      _wrongClicksWorker = ever<int>(c.wrongClicks, (value) {
        if (value > _prevWrongClicks &&
            (_mode == GameMode.timedChallenge || _mode == GameMode.speedRun)) {
          _resetCombo();

          if (mounted) {
            _shakeController.forward(from: 0);

            // _showPop(
            //   icon: Icons.warning_amber_rounded,
            //   emoji: '⚠️',
            //   color: _red,
            //   big: 'OOPS!',
            //   label: 'Wrong move',
            //   compact: true,
            // );
          }
        }

        _prevWrongClicks = value;
      });

      if (mounted) {
        _playEntrance();
        _maybeStartShowcase(c); // <-- add this
      }
    });
  }

  @override
  void dispose() {
    _comboTimer?.cancel();
    _livesWorker?.dispose();
    _wrongClicksWorker?.dispose();
    _arrowsWorker?.dispose();
    _masterWorker?.dispose();
    _shakeController.dispose();
    _drawController.dispose();
    _ambientController.dispose();
    _zoomController.dispose();
    _tc.dispose();
    _entranceController.dispose();
    _hintWorker?.dispose();
    _hintController.dispose();
    ShowcaseView.get().unregister();
    super.dispose();
  }

  double _fs(double size) => AppFontSize.s(context, size);

  // ---------------------------------------------------------------------------
  // BUILD
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final c = Get.find<GameController>();

    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        children: [
          // Premium ambient background (maze texture + drifting mode glow)
          Positioned.fill(child: RepaintBoundary(child: _buildBackground())),

          SafeArea(
            child: Column(
              children: [
                _enter(_topAnim, _topBar(c), dy: 0, scale: 1.25),

                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Column(
                        children: [
                          const SizedBox(height: 5),
                          _enter(
                            _statusAnim,
                            _sc(
                              k: _kStatus,
                              radius: 24,
                              title: 'your_progress'.tr,
                              desc: 'showcase_progress_desc'.tr,
                              child: _statusCard(c),
                            ),
                            dy: -60, // was -10, so it now drops in clearly from above
                          ),
                          const SizedBox(height: 5),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: _enter(
                                _boardAnim,
                                _boardCard(c),
                                dy: 20,
                                scale: 0.94,
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),
                          _enter(_bottomAnim, _dock(c), dy: 0, scale: 1.25),
                          const SizedBox(height: 5),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Centered action pop (combo / milestone / wrong / hint)
          Positioned.fill(
            child: IgnorePointer(
              child: Align(
                alignment: const Alignment(0, -0.1),
                child: _pop == null
                    ? const SizedBox.shrink()
                    : _ActionToast(
                        key: ValueKey(_pop!.id),
                        pop: _pop!,
                        onDone: () {
                          if (mounted && _pop != null) {
                            setState(() => _pop = null);
                          }
                        },
                      ),
              ),
            ),
          ),

          // Combo banner at the top, below the top bar
          Positioned(
            top: 132,
            left: 0,
            right: 0,
            child: SafeArea(
              child: IgnorePointer(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: _comboMsg == null
                      ? const SizedBox.shrink()
                      : _ComboBanner(
                          key: ValueKey(_comboMsg!.id),
                          msg: _comboMsg!,
                          onDone: () {
                            if (mounted && _comboMsg != null) {
                              setState(() => _comboMsg = null);
                            }
                          },
                        ),
                ),
              ),
            ),
          ),

          // Coin animation in the center
          Positioned.fill(
            child: IgnorePointer(
              child: Align(
                alignment: const Alignment(0, 0.05),
                child: _coinBurst == null
                    ? const SizedBox.shrink()
                    : _CoinBurst(
                        key: ValueKey(_coinBurst!.id),
                        data: _coinBurst!,
                        onDone: () {
                          if (mounted && _coinBurst != null) {
                            setState(() => _coinBurst = null);
                          }
                        },
                      ),
              ),
            ),
          ),

          // Result dialog covers the whole screen.
          Obx(() {
            final won = c.isWon.value;
            final over = c.isGameOver.value;

            if (!won && !over) {
              return const SizedBox.shrink();
            }

            // Timer mode loses because time has expired.
            final timeUp = !won && c.timedMode && c.timeLeft.value <= 0;

            // Timer and speed modes end on the wrong-move limit, not on lives.
            final limitReached =
                !won && !timeUp && (c.timedMode || _mode == GameMode.speedRun);

            return Positioned.fill(
              child: ResultDialog(
                key: ValueKey('$won-$timeUp-$limitReached'),
                won: won,
                timeUp: timeUp,
                limitReached: limitReached,
                stars: c.resultStars,
                earnedCoins: c.earnedCoins.value,
                coinBalance: c.coinBalance.value,
                title: won
                    ? 'result_level_cleared'.tr
                    : timeUp
                    ? 'result_times_up'.tr
                    : limitReached
                    ? 'result_limit_reached'.tr
                    : 'result_out_of_lives'.tr,

                message: won
                    ? (c.isDaily.value
                          ? 'daily_puzzle_solved'.tr
                          : 'result_msg_won'.tr)
                    : timeUp
                    ? 'result_msg_time'.tr
                    : limitReached
                    ? 'result_msg_limit'.trParams({
                        'count': '${c.modeConfig.maxWrongClicks}',
                      })
                    : 'result_msg_lives'.tr,

                primaryLabel: won
                    ? (c.isDaily.value
                          ? 'daily_puzzle_done'.tr
                          : 'next_level'.tr)
                    : 'try_again'.tr,
                secondaryLabel: won ? 'play_again'.tr : 'start_over'.tr,

                onPrimary: () {
                  if (won && c.isDaily.value) {
                    Get.until((route) => route.isFirst);
                  } else if (won) {
                    _offerReminderThenNext(c);
                  } else {
                    _restartLevel(c);
                  }
                },

                onSecondary: () => _restartLevel(c),
                onHome: () => Get.until((route) => route.isFirst),

                // Show the rewarded-ad button only after all hearts are lost
                // AND the continue switch is on.
                onWatchAd: !won && c.canShowRewardedForContinue
                    ? () => _watchRewardedAd(c)
                    : null,

                bonusClaimed: c.bonusClaimed.value,
                onWatchAdBonus: won && c.canShowRewardedForBonus
                    ? () => _watchAdForBonus(c)
                    : null,
              ),
            );
          }),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // BACKGROUND  (maze texture + two drifting mode-colored glows)
  // ---------------------------------------------------------------------------

  Widget _buildBackground() {
    return AnimatedBuilder(
      animation: _ambientController,
      builder: (context, _) {
        final drift = math.sin(_ambientController.value * math.pi) * 22;

        return Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _MazePainter(
                  color: (_isDark ? Colors.white : Colors.black).withValues(
                    alpha: _isDark ? 0.03 : 0.035,
                  ),
                ),
              ),
            ),
            Positioned(
              top: -150 + drift,
              right: -120,
              child: IgnorePointer(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 600),
                  width: 360,
                  height: 360,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        _modeColor.withValues(alpha: _isDark ? 0.26 : 0.15),
                        _modeColor.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -150 - drift,
              left: -150,
              child: IgnorePointer(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 600),
                  width: 340,
                  height: 340,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        _modeDeep.withValues(alpha: _isDark ? 0.18 : 0.10),
                        _modeDeep.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // TOP BAR  ( <  ↻   LEVEL 3 / name   coins )
  // ---------------------------------------------------------------------------

  Widget _topBar(GameController c) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
      child: SizedBox(
        height: 56,
        child: Row(
          spacing: 8,
          children: [
            // Back button
            _GlassIconButton(
              icon: Icons.arrow_back_ios_new_rounded,
              iconSize: 17,
              color: _textPrimary,
              glass: _glass,
              border: _glassBorder,
              onTap: () => _exit(c),
            ),
            // Restart button (with remaining count / AD badge)
            Obx(() {
              final left = c.restartsRemaining.value;
              final showBadge = c.canShowRewardedForRestart;
              return _sc(
                k: _kRestart,
                title: 'restart'.tr,
                desc: 'showcase_restart_desc'.tr,
                child: _GlassIconButton(
                  icon: Icons.refresh_rounded,
                  color: _modeColor,
                  glass: _glass,
                  border: _glassBorder,
                  turns: _restartTurns,
                  badge: showBadge
                      ? (left > 0 ? '$left' : 'ad_badge'.tr)
                      : null,
                  badgeColor: left > 0 ? _modeColor : _red,
                  onTap: () => _onRestartTap(c),
                ),
              );
            }),

            // Level title in the centre
            Expanded(
              child: Align(alignment: Alignment.center, child: _levelPill(c)),
            ),

            // Coin balance pill
            Obx(() {
              final coins = c.coinBalance.value;

              return GestureDetector(
                onTap: () {
                  // Get.to(() => const GameStoreScreen());
                },
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.fromLTRB(5, 0, 12, 0),
                  decoration: BoxDecoration(
                    color: _glass,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: _glassBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFFFFE9A0),
                              Color(0xFFFFB52E),
                              Color(0xFFE07F0E),
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: _gold.withValues(alpha: 0.35),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.monetization_on_rounded,
                          color: Color(0xFF7A3F00),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        coins >= 10000
                            ? '${(coins / 1000).toStringAsFixed(1)}k'
                            : '$coins',
                        style: TextStyle(
                          color: _textPrimary,
                          fontSize: _fs(13.5),
                          letterSpacing: -0.2,
                          fontWeight: FontWeight.w900,
                          fontFeatures: const [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _levelPill(GameController c) {
    return Obx(() {
      final level = c.level.value;
      // final designName = LevelDesigns.forLevel(level).name;

      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ShaderMask(
            shaderCallback: (r) => LinearGradient(
              colors: [
                Color.lerp(_modeColor, Colors.white, _isDark ? 0.25 : 0.0)!,
                _isDark ? _modeColor : _modeDeep,
              ],
            ).createShader(r),
            child: _AnimatedCount(
              value: c.isDaily.value
                  ? 'daily_puzzle'.tr
                  : 'level_title'.trParams({'level': '$level'}),
              style: TextStyle(
                color: Colors.white,
                fontSize: _fs(AppFontSize.xl + 2), // 18
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
              ),
            ),
          ),
          // AnimatedSwitcher(
          //   duration: const Duration(milliseconds: 180),
          //   child: Text(
          //     designName,
          //     key: ValueKey('$level-$designName'),
          //     maxLines: 1,
          //     overflow: TextOverflow.ellipsis,
          //     textAlign: TextAlign.center,
          //     style: TextStyle(
          //       color: _textSecondary,
          //       fontSize: _fs(AppFontSize.sm), // 11.5
          //       fontWeight: FontWeight.w600,
          //       letterSpacing: 0.2,
          //     ),
          //   ),
          // ),
        ],
      );
    });
  }

  // ---------------------------------------------------------------------------
  // STATUS CARD  ( arrows + progress  |  timer or hearts )
  // ---------------------------------------------------------------------------

  Widget _statusCard(GameController c) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: Color.lerp(_surface, _modeColor, _isDark ? 0.06 : 0.04),
        border: Border.all(
          color: _modeColor.withValues(alpha: _isDark ? 0.10 : 0.05),
          width: 0.6,
        ),
        boxShadow: [
          BoxShadow(
            color: _modeColor.withValues(alpha: _isDark ? 0.05 : 0.05),
            blurRadius: 30,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _MazePainter(
                    color: _modeColor.withValues(alpha: 0.06),
                    cell: 26,
                    seed: 9,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
              child: Row(
                spacing: 10,
                children: [
                  // Mode badge
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [_modeColor, _modeDeep],
                      ),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.15),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: _modeColor.withValues(alpha: 0.20),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.route_rounded,
                      color: Colors.white,
                      size: 21,
                    ),
                  ),

                  Expanded(
                    child: Obx(() {
                      final left = c.arrows.length;
                      final total = math.max(c.totalArrows.value, left);
                      final progress = total > 0
                          ? ((total - left) / total).clamp(0.0, 1.0)
                          : 0.0;

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'arrows'.tr,
                                style: TextStyle(
                                  color: _textSecondary,
                                  fontSize: _fs(AppFontSize.sm),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                'arrows_left'.trParams({'count': '$left'}),
                                style: TextStyle(
                                  color: _textPrimary,
                                  fontSize: _fs(13.5),
                                  letterSpacing: -0.2,
                                  fontWeight: FontWeight.w900,
                                  fontFeatures: const [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 7),
                          _GradientProgress(
                            value: progress,
                            track: _isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : Colors.black.withValues(alpha: 0.07),
                            colors: [_modeColor, _modeDeep],
                          ),
                        ],
                      );
                    }),
                  ),

                  Obx(() => c.timedMode ? _timerChip(c) : _heartsChip(c)),

                  // Pause / Play — timer modes only
                  Obx(() {
                    if (!c.timedMode) {
                      return const SizedBox.shrink();
                    }

                    return _GlassIconButton(
                      icon: c.isPaused.value
                          ? Icons.play_arrow_rounded
                          : Icons.pause_rounded,
                      color: _modeColor,
                      glass: _glass,
                      iconSize: 24,
                      border: _glassBorder,
                      size: 40,
                      onTap: () {
                        _tapFeedback();
                        c.togglePause();
                      },
                    );
                  }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heartsChip(GameController c) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _red.withValues(alpha: _isDark ? 0.12 : 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _red.withValues(alpha: 0.03)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < c.modeConfig.startingLives; i++)
            Padding(
              padding: EdgeInsets.only(left: i == 0 ? 0 : 3),
              child: AnimatedScale(
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOutBack,
                scale: i < c.lives.value ? 1.1 : 0.9,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 140),
                  transitionBuilder: (ch, a) =>
                      ScaleTransition(scale: a, child: ch),
                  child: Icon(
                    i < c.lives.value
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    key: ValueKey(i < c.lives.value),
                    color: i < c.lives.value
                        ? _red
                        : _textSecondary.withValues(alpha: 0.40),
                    size: 24,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _timerChip(GameController c) {
    final left = c.timeLeft.value;
    final urgent = left <= 10 && !c.isWon.value;
    final color = urgent ? _red : _modeColor;

    final minutes = (left ~/ 60).toString().padLeft(2, '0');
    final seconds = (left % 60).toString().padLeft(2, '0');

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: urgent ? 1 : 0),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
      builder: (context, urgency, child) {
        return AnimatedScale(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeInOut,
          scale: 1.0 + (urgent && left.isOdd ? 0.060 : 0.0),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeInOut,
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            decoration: BoxDecoration(
              color: color.withValues(
                alpha: (_isDark ? 0.12 : 0.08) + (0.08 * urgency),
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: color.withValues(alpha: 0.03 + (0.10 * urgency)),
              ),
              boxShadow: urgent
                  ? [
                      BoxShadow(
                        color: color.withValues(alpha: 0.10 + (0.10 * urgency)),
                        blurRadius: 10 + (6 * urgency),
                        spreadRadius: 1 * urgency,
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.timer, color: color, size: 24),
                const SizedBox(width: 3),
                Text(
                  '$minutes:$seconds',
                  style: TextStyle(
                    color: color,
                    fontSize: 14.5,
                    letterSpacing: -0.2,
                    fontWeight: FontWeight.w900,
                    fontFeatures: const [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // BOARD
  // ---------------------------------------------------------------------------

  Widget _boardCard(GameController c) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = math.max(1, c.gridCols);
        final rows = math.max(1, c.gridRows);
        final aspect = (cols / rows).clamp(0.55, 1.45).toDouble();

        final availableWidth = math.max(0.0, constraints.maxWidth - 20);
        final availableHeight = math.max(0.0, constraints.maxHeight - 8);

        var width = availableWidth;
        var height = width / aspect;

        if (height > availableHeight) {
          height = availableHeight;
          width = height * aspect;
        }

        final radius = (math.min(width, height) * 0.055)
            .clamp(14.0, 24.0)
            .toDouble();

        return Center(
          child: AnimatedBuilder(
            animation: _shakeController,
            builder: (_, child) {
              final t = _shakeController.value;
              final dx = math.sin(t * math.pi * 6) * (1 - t) * 9;
              return Transform.translate(offset: Offset(dx, 0), child: child);
            },
            // Transparent board: no fill, no border, no shadow.
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(radius),
                child: _board(c),
              ),
            ),
          ),
        );
      },
    );
  }

  /// The zoom viewer and the stack are built once. Only the layers inside
  /// react to the game state (dots and arrows), each in its own Obx, so an
  /// arrow animation frame no longer rebuilds the whole board.
  Widget _board(GameController c) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final boardSize = Size(constraints.maxWidth, constraints.maxHeight);
        _boardSize = boardSize;

        return InteractiveViewer(
          transformationController: _tc,
          minScale: _minZoom,
          maxScale: _maxZoom,
          panEnabled: true,
          scaleEnabled: true,
          constrained: true,
          clipBehavior: Clip.hardEdge,
          boundaryMargin: EdgeInsets.zero,
          child: SizedBox(
            width: boardSize.width,
            height: boardSize.height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Grid lines layer (vertical + horizontal), fades in/out.
                // Plain widget: no Obx, driven by _showGrid via setState.
                IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: _showGrid ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOut,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: GridLinesPainter(
                          cols: c.gridCols,
                          rows: c.gridRows,
                          isDark: _isDark,
                        ),
                      ),
                    ),
                  ),
                ),

                Obx(() {
                  final cells = c.visibleDotCells.toSet();

                  return AnimatedDotGrid(
                    cols: c.gridCols,
                    rows: c.gridRows,
                    visible: cells,
                    isDark: _isDark,
                    dotScale: 0.10,
                  );
                }),

                // Arrow layer: repaints on its own every animation frame.
                Obx(() {
                  final current = c.arrows.toList(growable: false);
                  final won = c.isWon.value;
                  final over = c.isGameOver.value;
                  final highlightedArrow = c.hintArrow.value;

                  // Safety net: catches clears even if the list worker misses.
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => _syncArrows(c),
                  );

                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (details) {
                      if (won ||
                          over ||
                          boardSize.width <= 0 ||
                          boardSize.height <= 0) {
                        return;
                      }

                      final position = details.localPosition;

                      _handleBoardTap(
                        c,
                        Offset(
                          position.dx / boardSize.width,
                          position.dy / boardSize.height,
                        ),
                        won: won,
                        over: over,
                      );
                    },
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: ArrowPainter(
                          arrows: current,
                          isDark: _isDark,
                          gridRows: c.gridRows,
                          gridCols: c.gridCols,
                          appearanceProgress: 1.0,
                          appearance: _drawController,
                          hintArrow: highlightedArrow,
                          hintAnimation: _hintController,
                          arrowColor: _themeArrowColor,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // DOCK  ( 💡  grid  +  - )
  // ---------------------------------------------------------------------------

  Widget _dock(GameController c) {
    return Obx(() {
      final remaining = c.hintsRemaining.value;

      return Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: _glass,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: _hairline),
          boxShadow: [
            BoxShadow(
              color: _modeColor.withValues(alpha: _isDark ? 0.14 : 0.10),
              blurRadius: 26,
              offset: const Offset(0, 10),
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: _isDark ? 0.25 : 0.05),
              blurRadius: 30,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _sc(
              k: _kHint,
              position: TooltipPosition.top,
              title: 'hint'.tr,
              desc: 'showcase_hint_desc'.tr,

              child: _DockButton(
                icon: Icons.lightbulb_rounded,
                color: const Color(0xFFFFB300),
                badge: c.hintsFree
                    ? null
                    : (remaining > 0 ? '$remaining' : 'ad_badge'.tr),
                badgeColor: remaining > 0 ? _modeColor : _red,
                onTap: () => _onHint(c),
              ),
            ),
            const SizedBox(width: 8),
            _sc(
              k: _kGrid,
              position: TooltipPosition.top,
              title: 'grid'.tr,
              desc: 'showcase_grid_desc'.tr,

              child: _DockButton(
                icon: Icons.grid_4x4_rounded,
                color: _showGrid ? _modeColor : _textSecondary,
                active: _showGrid,
                onTap: _toggleGrid,
              ),
            ),
            Container(
              width: 1,
              height: 28,
              margin: const EdgeInsets.symmetric(horizontal: 10),
              color: _hairline,
            ),
            _sc(
              k: _kZoom,
              position: TooltipPosition.top,
              last: true,
              // <-- add this
              title: 'zoom'.tr,
              desc: 'showcase_zoom_desc'.tr,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _DockButton(
                    icon: Icons.zoom_in_rounded,
                    color: _modeColor,
                    onTap: _zoomIn,
                  ),
                  const SizedBox(width: 8),
                  _DockButton(
                    icon: Icons.zoom_out_rounded,
                    color: _modeColor,
                    onTap: _zoomOut,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}

// =============================================================================
// ACTION POP (center-screen combo / milestone toast)
// =============================================================================

class _ActionPop {
  final int id;
  final IconData icon;
  final String? emoji;
  final Color color;
  final String big;
  final String? label;
  final bool compact;

  const _ActionPop({
    required this.id,
    required this.icon,
    this.emoji,
    required this.color,
    required this.big,
    this.label,
    this.compact = false,
  });
}

class _ActionToast extends StatefulWidget {
  final _ActionPop pop;
  final VoidCallback onDone;

  const _ActionToast({super.key, required this.pop, required this.onDone});

  @override
  State<_ActionToast> createState() => _ActionToastState();
}

class _ActionToastState extends State<_ActionToast>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  late final Animation<double> _scale;
  late final Animation<double> _opacity;
  late final Animation<double> _lift;
  late final Animation<double> _iconScale;
  late final Animation<double> _ringScale;
  late final Animation<double> _ringOpacity;
  late final Animation<double> _textScale;
  late final Animation<double> _glow;
  late final Animation<double> _rotation;

  @override
  void initState() {
    super.initState();

    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );

    _scale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: 0.55,
          end: 1.15,
        ).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 25,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 1.15,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeOut)),
        weight: 15,
      ),
      TweenSequenceItem(tween: ConstantTween(1.0), weight: 40),
      TweenSequenceItem(
        tween: Tween(
          begin: 1.0,
          end: 0.88,
        ).chain(CurveTween(curve: Curves.easeIn)),
        weight: 20,
      ),
    ]).animate(_c);

    _opacity = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 12),
      TweenSequenceItem(tween: ConstantTween(1.0), weight: 68),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 20),
    ]).animate(_c);

    _lift = Tween<double>(
      begin: 20,
      end: -35,
    ).chain(CurveTween(curve: Curves.easeOutCubic)).animate(_c);

    _iconScale = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.05, 0.38, curve: Curves.elasticOut),
    );

    _ringScale = Tween<double>(begin: 0.35, end: 1.8).animate(
      CurvedAnimation(
        parent: _c,
        curve: const Interval(0.08, 0.55, curve: Curves.easeOutCubic),
      ),
    );

    _ringOpacity = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 0.8), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 0.8, end: 0.0), weight: 80),
    ]).animate(CurvedAnimation(parent: _c, curve: const Interval(0.05, 0.65)));

    _textScale = Tween<double>(begin: 0.65, end: 1.0).animate(
      CurvedAnimation(
        parent: _c,
        curve: const Interval(0.18, 0.48, curve: Curves.easeOutBack),
      ),
    );

    _glow = Tween<double>(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(
        parent: _c,
        curve: const Interval(0.1, 0.65, curve: Curves.easeInOut),
      ),
    );

    _rotation = Tween<double>(begin: -0.18, end: 0).animate(
      CurvedAnimation(
        parent: _c,
        curve: const Interval(0.05, 0.4, curve: Curves.easeOutBack),
      ),
    );

    _c.forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.pop;
    final compact = p.compact;

    final iconBox = compact ? 52.0 : 82.0;
    final iconSize = compact ? 40.0 : 64.0;

    final bigSize = AppFontSize.s(
      context,
      compact ? 26 : (p.big.length > 4 ? 34 : 58),
    );

    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        return Opacity(
          opacity: _opacity.value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, _lift.value),
            child: Transform.scale(
              scale: _scale.value,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildIcon(p, iconBox, iconSize),

                  const SizedBox(height: 12),

                  Transform.scale(
                    scale: _textScale.value,
                    child: Text(
                      p.big,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: bigSize,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: 1.2,
                        height: 1,
                        decoration: TextDecoration.none,
                        shadows: [
                          Shadow(
                            color: p.color.withValues(alpha: 0.9),
                            blurRadius: 18 * _glow.value,
                          ),
                          Shadow(
                            color: p.color.withValues(alpha: 0.5),
                            blurRadius: 32 * _glow.value,
                          ),
                          const Shadow(
                            color: Colors.black54,
                            blurRadius: 8,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (p.label != null) ...[
                    const SizedBox(height: 9),
                    Transform.scale(
                      scale: _textScale.value,
                      child: Text(
                        p.label!.toUpperCase(),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: compact ? 11 : 14,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2.2,
                          color: p.color,
                          shadows: [
                            Shadow(
                              color: p.color.withValues(alpha: 0.6),
                              blurRadius: 12,
                            ),
                          ],
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildIcon(_ActionPop p, double box, double size) {
    final emoji = p.emoji == null
        ? null
        : '${p.emoji!.replaceAll('\uFE0F', '')}\uFE0F';

    return SizedBox(
      width: box * 1.8,
      height: box * 1.45,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Expanding energy ring.
          Transform.scale(
            scale: _ringScale.value,
            child: Opacity(
              opacity: (_ringOpacity.value * 0.6).clamp(0.0, 1.0),
              child: Container(
                width: box * 0.8,
                height: box * 0.8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: p.color, width: 2),
                ),
              ),
            ),
          ),

          // Soft radial glow.
          Container(
            width: box * 1.15,
            height: box * 1.15,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: p.color.withValues(alpha: 0.22 * _glow.value),
                  blurRadius: 35,
                  spreadRadius: 5,
                ),
              ],
            ),
          ),

          // Rotating icon entrance.
          Transform.rotate(
            angle: _rotation.value,
            child: Transform.scale(
              scale: _iconScale.value,
              child: SizedBox(
                width: box,
                height: box,
                child: Center(
                  child: emoji != null
                      ? Text(
                          emoji,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: size,
                            height: 1,
                            decoration: TextDecoration.none,
                            shadows: [
                              Shadow(
                                color: p.color.withValues(alpha: 0.65),
                                blurRadius: 22,
                              ),
                            ],
                          ),
                        )
                      : Icon(
                          p.icon,
                          size: size,
                          color: p.color,
                          shadows: [
                            Shadow(
                              color: p.color.withValues(alpha: 0.8),
                              blurRadius: 22,
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),

          // Small energy particles.
          ...List.generate(8, (index) {
            final angle = index * (math.pi / 4);
            final progress = Curves.easeOut.transform(_c.value.clamp(0.0, 1.0));

            final distance = (box * 0.15) + (box * 0.48 * progress);

            return Transform.translate(
              offset: Offset(
                math.cos(angle) * distance,
                math.sin(angle) * distance,
              ),
              child: Opacity(
                opacity: (1 - progress).clamp(0.0, 1.0),
                child: Container(
                  width: index.isEven ? 5 : 3,
                  height: index.isEven ? 5 : 3,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: p.color,
                    boxShadow: [
                      BoxShadow(
                        color: p.color.withValues(alpha: 0.8),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

// PREMIUM COMBO BANNER — OPEN ANIMATED DESIGN
class _ComboMsg {
  final int id;
  final String emoji;
  final Color color;
  final String title;
  final int streak;

  const _ComboMsg({
    required this.id,
    required this.emoji,
    required this.color,
    required this.title,
    required this.streak,
  });
}

class _ComboBanner extends StatefulWidget {
  final _ComboMsg msg;
  final VoidCallback onDone;

  const _ComboBanner({super.key, required this.msg, required this.onDone});

  @override
  State<_ComboBanner> createState() => _ComboBannerState();
}

class _ComboBannerState extends State<_ComboBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  late final Animation<double> _opacity;
  late final Animation<double> _exitSlide;

  late final Animation<double> _iconScale;
  late final Animation<double> _iconRotation;
  late final Animation<double> _iconSlide;

  late final Animation<double> _titleSlide;
  late final Animation<double> _titleOpacity;
  late final Animation<double> _titleScale;

  late final Animation<double> _subtitleSlide;
  late final Animation<double> _subtitleOpacity;

  late final Animation<double> _streakScale;
  late final Animation<double> _streakOpacity;


  @override
  void initState() {
    super.initState();

    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );

    // Overall visibility: smooth entrance, hold and exit.
    _opacity = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 0,
          end: 1,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 12,
      ),
      TweenSequenceItem(tween: ConstantTween<double>(1), weight: 76),
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 1,
          end: 0,
        ).chain(CurveTween(curve: Curves.easeInCubic)),
        weight: 12,
      ),
    ]).animate(_c);

    // Exit movement.
    _exitSlide = Tween<double>(begin: 0, end: -14).animate(
      CurvedAnimation(
        parent: _c,
        curve: const Interval(0.88, 1.0, curve: Curves.easeInCubic),
      ),
    );

    // Premium emoji spring entrance.
    _iconScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 0.55,
          end: 1.12,
        ).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 65,
      ),
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 1.12,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 35,
      ),
    ]).animate(CurvedAnimation(parent: _c, curve: const Interval(0.0, 0.27)));

    _iconRotation = Tween<double>(begin: -0.16, end: 0).animate(
      CurvedAnimation(
        parent: _c,
        curve: const Interval(0.0, 0.24, curve: Curves.easeOutCubic),
      ),
    );

    _iconSlide = Tween<double>(begin: 22, end: 0).animate(
      CurvedAnimation(
        parent: _c,
        curve: const Interval(0.0, 0.24, curve: Curves.easeOutCubic),
      ),
    );

    // Main title reveal.
    _titleSlide = Tween<double>(begin: 16, end: 0).animate(
      CurvedAnimation(
        parent: _c,
        curve: const Interval(0.10, 0.30, curve: Curves.easeOutCubic),
      ),
    );

    _titleOpacity = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.10, 0.28, curve: Curves.easeOut),
    );

    _titleScale = Tween<double>(begin: 0.94, end: 1.0).animate(
      CurvedAnimation(
        parent: _c,
        curve: const Interval(0.10, 0.30, curve: Curves.easeOutCubic),
      ),
    );

    // Subtitle reveal.
    _subtitleSlide = Tween<double>(begin: 10, end: 0).animate(
      CurvedAnimation(
        parent: _c,
        curve: const Interval(0.20, 0.36, curve: Curves.easeOutCubic),
      ),
    );

    _subtitleOpacity = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.20, 0.36, curve: Curves.easeOut),
    );

    // Combo streak counter entrance.
    _streakScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 0.65,
          end: 1.15,
        ).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 70,
      ),
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 1.15,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 30,
      ),
    ]).animate(CurvedAnimation(parent: _c, curve: const Interval(0.24, 0.43)));

    _streakOpacity = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.24, 0.36, curve: Curves.easeOut),
    );

    // Soft accent glow.

    _c.forward().whenComplete(() {
      if (mounted) {
        widget.onDone();
      }
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.msg;
    final Color accent = m.color;

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, child) {
          return Opacity(
            opacity: _opacity.value.clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, _exitSlide.value),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Animated emoji.
                  Transform.translate(
                    offset: Offset(0, _iconSlide.value),
                    child: Transform.rotate(
                      angle: _iconRotation.value,
                      child: Transform.scale(
                        scale: _iconScale.value,
                        child: Text(
                          m.emoji.replaceAll('\uFE0F', ''),
                          style: TextStyle(
                            fontSize: AppFontSize.s(context, 42),
                            height: 1.05,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 14),

                  // Title and subtitle.
                  Flexible(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Opacity(
                          opacity: _titleOpacity.value.clamp(0.0, 1.0),
                          child: Transform.translate(
                            offset: Offset(_titleSlide.value, 0),
                            child: Transform.scale(
                              alignment: Alignment.centerLeft,
                              scale: _titleScale.value,
                              child: Text(
                                m.title.tr.toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: accent,
                                  fontSize: AppFontSize.s(context, 24),
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.15,
                                  height: 1.05,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 7),

                        Opacity(
                          opacity: _subtitleOpacity.value.clamp(0.0, 1.0),
                          child: Transform.translate(
                            offset: Offset(_subtitleSlide.value, 0),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  m.streak > 1
                                      ? 'combo_streak'.tr
                                      : 'perfect_move'.tr,
                                  style: TextStyle(
                                    color: accent.withValues(alpha: 0.80),
                                    fontSize: AppFontSize.s(context, 10),
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.7,
                                    height: 1.1,
                                    decoration: TextDecoration.none,
                                  ),
                                ),

                                if (m.streak > 1) ...[
                                  const SizedBox(width: 10),

                                  Container(
                                    width: 4,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: accent.withValues(alpha: 0.65),
                                      shape: BoxShape.circle,
                                    ),
                                  ),

                                  const SizedBox(width: 10),

                                  // Animated streak number.
                                  Opacity(
                                    opacity: _streakOpacity.value.clamp(
                                      0.0,
                                      1.0,
                                    ),
                                    child: Transform.scale(
                                      scale: _streakScale.value,
                                      child: Text(
                                        'x${m.streak}',
                                        style: TextStyle(
                                          color: accent,
                                          fontSize: AppFontSize.s(context, 15),
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 0.4,
                                          height: 1.0,
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// =============================================================================
// COIN BURST — PREMIUM SMOOTH ANIMATION
// =============================================================================

class _CoinBurstData {
  final int id;
  final int coins;

  const _CoinBurstData({required this.id, required this.coins});
}

class _CoinBurst extends StatefulWidget {
  final _CoinBurstData data;
  final VoidCallback onDone;

  const _CoinBurst({super.key, required this.data, required this.onDone});

  @override
  State<_CoinBurst> createState() => _CoinBurstState();
}

class _CoinBurstState extends State<_CoinBurst>
    with SingleTickerProviderStateMixin {
  static const Color _gold = Color(0xFFFFC857);
  static const Color _goldLight = Color(0xFFFFE6A0);

  static const int _particles = 10;
  static const double _pi2 = math.pi * 2;

  late final AnimationController _controller;

  double _interval(double start, double end, Curve curve) {
    final value = ((_controller.value - start) / (end - start)).clamp(0.0, 1.0);
    return curve.transform(value);
  }

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1250),
    );

    _controller.forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 240,
      height: 240,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final t = _controller.value;

          // Smooth entrance and exit.
          final entrance = _interval(0.0, 0.30, Curves.easeOutBack);

          final fade = (1.0 - _interval(0.76, 1.0, Curves.easeInCubic)).clamp(
            0.0,
            1.0,
          );

          // Coin movement.
          final rotation =
              _interval(0.0, 0.70, Curves.easeOutCubic) * _pi2 * 1.5;

          final lift = -_interval(0.10, 0.90, Curves.easeOutCubic) * 22;

          // Particle explosion.
          final burst = _interval(0.12, 0.78, Curves.easeOutCubic);

          // Text entrance.
          final textScale = _interval(0.20, 0.46, Curves.easeOutBack);

          // Gentle glow pulse.
          final glowPulse = 0.92 + math.sin(t * math.pi * 3) * 0.08;

          return Opacity(
            opacity: fade,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                // ---------------------------------------------------------
                // GOLDEN GLOW
                // ---------------------------------------------------------
                Transform.scale(
                  scale: entrance * glowPulse,
                  child: Container(
                    width: 160,
                    height: 160,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          _gold.withValues(alpha: 0.30),
                          _gold.withValues(alpha: 0.12),
                          _gold.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),

                // ---------------------------------------------------------
                // OUTWARD FLYING COINS
                // ---------------------------------------------------------
                for (int i = 0; i < _particles; i++)
                  _buildParticle(i, burst, lift),

                // ---------------------------------------------------------
                // MAIN COIN
                // ---------------------------------------------------------
                Transform.translate(
                  offset: Offset(0, lift),
                  child: Transform.scale(
                    scale: entrance,
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0015)
                        ..rotateY(rotation),
                      child: const Icon(
                        Icons.monetization_on_rounded,
                        color: _gold,
                        size: 88,
                        shadows: [
                          Shadow(color: Color(0x66FF9A00), blurRadius: 20),
                          Shadow(color: Color(0x44FFFFFF), blurRadius: 4),
                        ],
                      ),
                    ),
                  ),
                ),

                // ---------------------------------------------------------
                // COIN REWARD TEXT
                // ---------------------------------------------------------
                Transform.translate(
                  offset: Offset(0, 68 + lift),
                  child: Transform.scale(
                    scale: textScale,
                    child: Text(
                      '+${widget.data.coins}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                        shadows: [
                          Shadow(color: Color(0xFFFF9A00), blurRadius: 12),
                          Shadow(color: Colors.black38, blurRadius: 4),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildParticle(int index, double burst, double lift) {
    final angle = (index / _particles) * _pi2;

    final delay = (index % 3) * 0.035;

    final progress = ((burst - delay) / (1.0 - delay)).clamp(0.0, 1.0);

    final distance = (index.isEven ? 94.0 : 70.0) * progress;

    final size = index.isEven ? 20.0 : 15.0;

    final opacity = (1.0 - progress).clamp(0.0, 1.0);

    return Transform.translate(
      offset: Offset(
        math.cos(angle) * distance,
        math.sin(angle) * distance + lift * progress,
      ),
      child: Opacity(
        opacity: opacity,
        child: Transform.rotate(
          angle: angle + progress * math.pi,
          child: Icon(
            Icons.monetization_on_rounded,
            color: index.isEven ? _gold : _goldLight,
            size: size,
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// MAZE TEXTURE PAINTER (same as intro + level screens)
// =============================================================================

class _MazePainter extends CustomPainter {
  final Color color;
  final double cell;
  final int seed;

  const _MazePainter({required this.color, this.cell = 36, this.seed = 11});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;

    final rnd = math.Random(seed);

    for (double y = 0; y < size.height; y += cell) {
      for (double x = 0; x < size.width; x += cell) {
        if (rnd.nextBool()) {
          canvas.drawLine(Offset(x, y), Offset(x + cell, y), paint);
        } else {
          canvas.drawLine(Offset(x, y), Offset(x, y + cell), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MazePainter old) =>
      old.color != color || old.cell != cell || old.seed != seed;
}

// =============================================================================
// GRADIENT PROGRESS BAR
// =============================================================================

class _GradientProgress extends StatelessWidget {
  final double value;
  final Color track;
  final List<Color> colors;

  const _GradientProgress({
    required this.value,
    required this.track,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Stack(
            children: [
              Container(height: 8, color: track),
              FractionallySizedBox(
                widthFactor: v.clamp(0.0, 1.0),
                child: Container(
                  height: 8,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: colors),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// =============================================================================
// ANIMATED COUNT (level title)
// =============================================================================

class _AnimatedCount extends StatelessWidget {
  final String value;
  final TextStyle style;

  const _AnimatedCount({required this.value, required this.style});

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 130),
      switchInCurve: Curves.easeOutBack,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(scale: anim, child: child),
      ),
      child: Text(value, key: ValueKey(value), style: style),
    );
  }
}

// GLASS ICON BUTTON (top bar)
class _GlassIconButton extends StatefulWidget {
  final IconData icon;
  final double iconSize;
  final double size;
  final Color color;
  final Color glass;
  final Color border;
  final double turns;
  final String? badge;
  final Color badgeColor;
  final VoidCallback onTap;

  const _GlassIconButton({
    required this.icon,
    required this.color,
    required this.glass,
    required this.border,
    required this.onTap,
    this.iconSize = 22,
    this.size = 44,
    this.turns = 0,
    this.badge,
    this.badgeColor = const Color(0xFF2F80FF),
  });

  @override
  State<_GlassIconButton> createState() => _GlassIconButtonState();
}

class _GlassIconButtonState extends State<_GlassIconButton> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final badgeTextColor = widget.badgeColor.computeLuminance() > 0.7
        ? Colors.black
        : Colors.white;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.9 : 1.0,
        duration: const Duration(milliseconds: 70),
        curve: Curves.easeOut,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                color: widget.glass,
                shape: BoxShape.circle,
                border: Border.all(color: widget.border),
                boxShadow: [
                  BoxShadow(
                    color: widget.color.withValues(alpha: 0.12),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Center(
                child: AnimatedRotation(
                  turns: widget.turns,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  child: Icon(
                    widget.icon,
                    size: widget.iconSize,
                    color: widget.color,
                  ),
                ),
              ),
            ),
            if (widget.badge != null)
              Positioned(
                top: -7,
                right: -7,
                child: Container(
                  constraints: const BoxConstraints(
                    minWidth: 22,
                    minHeight: 22,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: widget.badgeColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.surface,
                      width: isDark ? 1.2 : 1.2,
                    ),
                  ),
                  child: Text(
                    widget.badge!,
                    style: TextStyle(
                      color: badgeTextColor,
                      fontSize: AppFontSize.s(context, 10),
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// DOCK BUTTON (hint / grid / zoom)
class _DockButton extends StatefulWidget {
  final IconData icon;
  final Color color;
  final bool active;
  final String? badge;
  final Color badgeColor;
  final VoidCallback onTap;

  const _DockButton({
    required this.icon,
    required this.color,
    required this.onTap,
    this.active = false,
    this.badge,
    this.badgeColor = const Color(0xFF2F80FF),
  });

  @override
  State<_DockButton> createState() => _DockButtonState();
}

class _DockButtonState extends State<_DockButton> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.9 : 1.0,
        duration: const Duration(milliseconds: 70),
        curve: Curves.easeOut,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        widget.color.withValues(
                          alpha: widget.active ? 0.30 : 0.18,
                        ),
                        widget.color.withValues(
                          alpha: widget.active ? 0.14 : 0.06,
                        ),
                      ],
                    ),
                    border: Border.all(
                      color: widget.color.withValues(
                        alpha: widget.active ? 0.55 : 0.22,
                      ),
                    ),
                    boxShadow: widget.active
                        ? [
                            BoxShadow(
                              color: widget.color.withValues(alpha: 0.30),
                              blurRadius: 14,
                              offset: const Offset(0, 5),
                            ),
                          ]
                        : null,
                  ),
                  child: Center(
                    child: Icon(widget.icon, size: 27, color: widget.color),
                  ),
                ),
              ),
              if (widget.badge != null)
                Positioned(
                  top: -4,
                  right: -4,
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 20,
                      minHeight: 20,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: widget.badgeColor,
                      shape: BoxShape.rectangle,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.surface,
                        width: isDark ? 1.2 : 1.2,
                      ),
                    ),
                    child: Text(
                      widget.badge!,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: AppFontSize.s(context, 9),
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
