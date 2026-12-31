import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../constants/app_font_size.dart';
import '../../controller/game_controller.dart';
import '../../model/daily_reward.dart';
import '../../modes/game_mode.dart';
import '../../modes/game_mode_config.dart';
import '../../services/ads/ad_config.dart';
import '../../services/ads/native_ad_service.dart';
import '../../services/analytics_service.dart';
import '../../services/notification_service.dart';
import '../../services/remote_config_service.dart';
import '../../storage/game_storage.dart';
import '../../storage/settings_storage.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/daily_reward_dialog.dart';
import '../../widgets/optional_update_dialog.dart';
import '../../widgets/reminder_offer.dart';
import '../../widgets/streak_save_dialog.dart';
import '../../services/vibration_service.dart';
import '../customization/customization_screen.dart';
import '../level/level_screen.dart';
import 'game_screen.dart';
import '../settings/settings_screen.dart';

class GameIntroScreen extends StatefulWidget {
  const GameIntroScreen({super.key});

  @override
  State<GameIntroScreen> createState() => _GameIntroScreenState();
}

class _GameIntroScreenState extends State<GameIntroScreen>
    with TickerProviderStateMixin {
  static const Color _darkBg = Color(0xFF07080F);
  static const Color _darkSurface = Color(0xFF12141F);
  static const Color _darkTextPrimary = Color(0xFFF7F7FC);
  static const Color _darkTextSecondary = Color(0xFF8E92AB);

  static const Color _lightBg = Color(0xFFF4F5FA);
  static const Color _lightSurface = Color(0xFFFFFFFF);
  static const Color _lightTextPrimary = Color(0xFF14162A);
  static const Color _lightTextSecondary = Color(0xFF6F7390);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;

  Color get _bg => _isDark ? _darkBg : _lightBg;

  Color get _surface => _isDark ? _darkSurface : _lightSurface;

  Color get _textPrimary => _isDark ? _darkTextPrimary : _lightTextPrimary;

  Color get _textSecondary =>
      _isDark ? _darkTextSecondary : _lightTextSecondary;

  Color get _hairline => _isDark
      ? Colors.white.withValues(alpha: 0.08)
      : Colors.black.withValues(alpha: 0.07);

  int _coinCount = GameStorage.totalCoins();
  int _selectedMode = 0;

  late final AnimationController _intro;
  late final AnimationController _ambient;
  late final PageController _pageController;

  final List<_GameMode> _modes = [
    _GameMode(
      titleKey: 'normal_mode',
      taglineKey: 'tagline_normal',
      subtitleKey: 'subtitle_normal',
      detailKey: 'detail_lives',
      detailParams: {
        'count': '${GameModeConfig.forMode(GameMode.normal).startingLives}',
      },
      detailIcon: Icons.favorite_rounded,
      icon: Icons.explore_rounded,
      color: const Color(0xFF8175FF),
      colorDeep: const Color(0xFF4B3FD1),
      featureKeys: const [
        'feature_no_timer',
        'feature_lives_system',
        'feature_relaxed_pace',
      ],
      ctaKey: 'cta_start_playing',
      ctaIcon: Icons.play_arrow_rounded,
    ),
    _GameMode(
      titleKey: 'timed_challenge',
      taglineKey: 'tagline_timed',
      subtitleKey: 'subtitle_timed',
      detailKey: 'detail_time_limit',
      detailIcon: Icons.hourglass_bottom_rounded,
      icon: Icons.timer_rounded,
      color: const Color(0xFFFFB34F),
      colorDeep: const Color(0xFFD9681C),
      featureKeys: const [
        'feature_countdown',
        'feature_quick_decisions',
        'feature_beat_clock',
      ],
      ctaKey: 'cta_start_challenge',
      ctaIcon: Icons.timer_rounded,
    ),
    _GameMode(
      titleKey: 'speed_run',
      taglineKey: 'tagline_speed',
      subtitleKey: 'subtitle_speed',
      detailKey: 'detail_seconds',
      detailParams: {
        'count':
            '${GameModeConfig.forMode(GameMode.speedRun).sessionDurationSeconds}',
      },
      detailIcon: Icons.bolt_rounded,
      icon: Icons.bolt_rounded,
      color: const Color(0xFF35D68A),
      colorDeep: const Color(0xFF0C7F52),
      featureKeys: const [
        'feature_one_session',
        'feature_endless_puzzles',
        'feature_beat_record',
      ],
      ctaKey: 'cta_start_speed_run',
      ctaIcon: Icons.bolt_rounded,
    ),
  ];
  bool _isExitDialogOpen = false;

  @override
  void initState() {
    super.initState();

    _loadDefaultMode();

    _pageController = PageController(
      initialPage: _selectedMode,
      viewportFraction: 0.86,
    );

    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    )..forward();

    _ambient = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat(reverse: true);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Renews the coming days' reminders. Needs the app's translations.
      NotificationService.instance.refresh();
      _showStartDialogs();
    });
  }

  /// One after the other, so the two never sit on top of each other.
  Future<void> _showStartDialogs() async {
    if (!mounted) return;
    await showOptionalUpdateIfAvailable(context);
    await _offerDailyReward();
    if (!mounted) return;
    await showStreakSaveIfAvailable(context);
    if (!mounted) return;
    setState(() {}); // a saved streak shows its pill again
    await NotificationService.instance.enableByDefault();
  }

  Future<void> _offerDailyReward() async {
    if (!mounted) return;

    await showDailyRewardIfAvailable(context);

    if (!mounted) return;
    setState(() => _coinCount = GameStorage.totalCoins());
  }

  @override
  void dispose() {
    _intro.dispose();
    _ambient.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _loadDefaultMode() {
    final savedMode = SettingsStorage.getDefaultGameMode();

    switch (savedMode) {
      case 'Timed Challenge':
        _selectedMode = 1;
        break;
      case 'Speed Run':
        _selectedMode = 2;
        break;
      default:
        _selectedMode = 0;
    }
  }

  GameMode _gameModeAt(int index) {
    switch (index) {
      case 1:
        return GameMode.timedChallenge;
      case 2:
        return GameMode.speedRun;
      default:
        return GameMode.normal;
    }
  }

  GameMode get _selectedGameMode => _gameModeAt(_selectedMode);

  // --------------------------------------------------
  // LEVEL PROGRESS (per mode)
  // --------------------------------------------------

  _ModeProgress _progressFor(GameMode mode) {
    final saved = GameStorage.loadProgress(mode.name);
    final int cleared = ((saved?['levelsCompleted'] as num?)?.toInt() ?? 0)
        .clamp(0, 0x7fffffff)
        .toInt();
    final int current = GameStorage.unlockedLevel(
      mode.name,
    ).clamp(1, 0x7fffffff).toInt();
    final int totalStars = GameStorage.loadLevelStars(
      mode.name,
    ).values.fold<int>(0, (sum, stars) => sum + stars);

    return _ModeProgress(
      currentLevel: current,
      clearedLevels: cleared,
      totalStars: totalStars,
    );
  }

  Future<void> _startGame() async {
    VibrationService.tap();

    final mode = _selectedGameMode;

    final controller = Get.isRegistered<GameController>()
        ? Get.find<GameController>()
        : Get.put(GameController());

    controller.startMode(mode);

    await Get.to(
      () => const LevelScreen(),
      arguments: {'mode': mode.name},
      transition: Transition.rightToLeft,
      duration: const Duration(milliseconds: 350),
    );

    if (!mounted) return;

    setState(() {
      _coinCount = GameStorage.totalCoins();
    });
  }

  void _selectMode(int index) {
    if (index == _selectedMode) return;

    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeInOutCubic,
      );
    } else {
      VibrationService.tap();
      setState(() {
        _selectedMode = index;
      });
    }
  }

  void _onPageChanged(int index) {
    if (index == _selectedMode) return;

    VibrationService.tap();

    setState(() {
      _selectedMode = index;
    });
  }

  Future<void> _openDailyPuzzle() async {
    VibrationService.tap();
    AnalyticsService.instance.logEvent('daily_puzzle_opened');

    await Get.to(
      () => const GameScreen(),
      arguments: {'mode': GameMode.normal.name, 'daily': true},
      transition: Transition.rightToLeft,
      duration: const Duration(milliseconds: 350),
    );

    if (!mounted) return;

    setState(() => _coinCount = GameStorage.totalCoins());

    final today = DailyReward.dayNumber(DateTime.now());
    if (GameStorage.isDailyPuzzleSolved(today)) {
      await offerReminder(context, source: 'daily_puzzle');
    }
  }

  Widget _buildDailyPuzzleCard() {
    final solved = GameStorage.isDailyPuzzleSolved(
      DailyReward.dayNumber(DateTime.now()),
    );
    const accent = Color(0xFFFFB34F);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Material(
        color: _surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: _hairline),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: _openDailyPuzzle,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Icon(
                  solved
                      ? Icons.check_circle_rounded
                      : Icons.extension_rounded,
                  color: solved ? const Color(0xFF35D68A) : accent,
                  size: 30,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'daily_puzzle'.tr,
                        style: TextStyle(
                          color: _textPrimary,
                          fontWeight: FontWeight.w900,
                          fontSize: _f(AppFontSize.md),
                        ),
                      ),
                      Text(
                        solved
                            ? 'daily_puzzle_solved'.tr
                            : 'daily_puzzle_reward'.trParams({
                                'count':
                                    '${RemoteConfigService.instance.dailyPuzzleCoins}',
                              }),
                        style: TextStyle(
                          color: _textSecondary,
                          fontSize: _f(AppFontSize.sm),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: _textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openSettings() async {
    VibrationService.tap();

    await Get.to(() => const SettingsScreen());

    if (!mounted) return;

    final savedMode = SettingsStorage.getDefaultGameMode();

    final int newIndex;

    switch (savedMode) {
      case 'Timed Challenge':
        newIndex = 1;
        break;
      case 'Speed Run':
        newIndex = 2;
        break;
      default:
        newIndex = 0;
    }

    if (newIndex != _selectedMode) {
      setState(() {
        _selectedMode = newIndex;
      });

      if (_pageController.hasClients) {
        _pageController.jumpToPage(newIndex);
      }
    }
  }

  // --------------------------------------------------
  // REFINED SCREEN REVEAL ANIMATION
  // --------------------------------------------------

  Widget _reveal(double start, Widget child) {
    final animation = CurvedAnimation(
      parent: _intro,
      curve: Interval(
        start,
        math.min(1.0, start + 0.48),
        curve: Curves.easeOutQuart,
      ),
    );

    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final value = animation.value;

        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 12 * (1 - value)),
            child: Transform.scale(
              scale: 0.985 + (0.015 * value),
              child: child,
            ),
          ),
        );
      },
    );
  }

  Future<void> _showExitDialog() async {
    // Prevent multiple exit dialogs.
    if (_isExitDialogOpen || !mounted) return;

    _isExitDialogOpen = true;

    try {
      VibrationService.tap();

      final accent = _modes[_selectedMode].color;
      final showAd = AdConfig.nativeEnabled;

      final shouldExit = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return Dialog(
            backgroundColor: _surface,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 24,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 420,
                maxHeight: MediaQuery.of(dialogContext).size.height * 0.9,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'exit_dialog_title'.trParams({'app': 'app_name'.tr}),
                      style: TextStyle(
                        color: _textPrimary,
                        fontWeight: FontWeight.w900,
                        fontSize: _f(AppFontSize.title),
                      ),
                    ),
                    Text(
                      'exit_dialog_message'.tr,
                      style: TextStyle(
                        color: _textSecondary,
                        fontSize: _f(AppFontSize.md),
                      ),
                    ),
                    if (showAd) ...[
                      const SizedBox(height: 10),
                      NativeAdService(
                        placement: 'game_intro',
                        accent: accent,
                        isDark: _isDark,
                        surface: _surface,
                        textPrimary: _textPrimary,
                        textSecondary: _textSecondary,
                        key: const ValueKey('game_intro_native_ad'),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () {
                              Navigator.pop(dialogContext, false);
                            },
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: Text(
                              'exit_dialog_cancel'.tr,
                              style: TextStyle(
                                color: _textSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.pop(dialogContext, true);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF8175FF),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: Text(
                              'exit_dialog_confirm'.tr,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );

      if (!mounted) return;

      if (shouldExit == true) {
        await SystemNavigator.pop();
      }
    } finally {
      _isExitDialogOpen = false;
    }
  }

  double _f(double size) => AppFontSize.s(context, size);

  @override
  Widget build(BuildContext context) {
    final mode = _modes[_selectedMode];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _showExitDialog();
      },
      child: Scaffold(
        backgroundColor: _bg,
        body: Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: _buildBackground(mode),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
                    child: _reveal(0.0, _buildTopBar(mode)),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        // Space reserved for the heading + gaps (approx.)
                        const double headingAndGaps = 120;

                        final carouselHeight =
                            (constraints.maxHeight - headingAndGaps).clamp(
                              340.0,
                              520.0,
                            );

                        return SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          child: ConstrainedBox(
                            // Fill the viewport so the Column can center its content.
                            constraints: BoxConstraints(
                              minHeight: constraints.maxHeight,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                  ),
                                  child: _reveal(0.06, _buildHeading()),
                                ),
                                const SizedBox(height: 18),
                                _reveal(
                                  0.16,
                                  _buildCarousel(height: carouselHeight),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  if (RemoteConfigService.instance.dailyPuzzleEnabled)
                    _reveal(0.36, _buildDailyPuzzleCard()),
                  _reveal(0.42, _buildBottomBar(mode)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------
  // BACKGROUND
  // --------------------------------------------------

  Widget _buildBackground(_GameMode mode) {
    return AnimatedBuilder(
      animation: _ambient,
      builder: (context, _) {
        final drift = math.sin(_ambient.value * math.pi) * 16;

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
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 600),
                width: 360,
                height: 360,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      mode.color.withValues(alpha: _isDark ? 0.28 : 0.16),
                      mode.color.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -140 - drift,
              left: -150,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 600),
                width: 340,
                height: 340,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      mode.colorDeep.withValues(alpha: _isDark ? 0.20 : 0.11),
                      mode.colorDeep.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // --------------------------------------------------
  // TOP BAR
  // --------------------------------------------------
  Widget _buildTopBar(_GameMode mode) {
    return Row(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeInOutCubic,
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [mode.color, mode.colorDeep],
            ),
            borderRadius: BorderRadius.circular(16),

            boxShadow: [
              BoxShadow(
                color: mode.color.withValues(alpha: 0.35),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: const Icon(Icons.route_rounded, color: Colors.white, size: 24),
        ),
        // SizedBox(
        //   width: 46,
        //   height: 46,
        //   child: ClipRRect(
        //     borderRadius: BorderRadius.circular(16),
        //     child: Image.asset(
        //       'assets/images/app_logo.png',
        //       width: 46,
        //       height: 46,
        //       fit: BoxFit.cover,
        //     ),
        //   ),
        // ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'app_name'.tr,
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: _f(AppFontSize.title),
                  letterSpacing: -0.6,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                'app_tagline'.tr,
                style: TextStyle(
                  color: _textSecondary,
                  fontSize: _f(AppFontSize.sm),
                  letterSpacing: 0.3,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        ..._buildStreakPill(),
        _buildCoinPill(),
        const SizedBox(width: 9),
        _glassIconButton(icon: Icons.settings_rounded, onTap: _openSettings),
      ],
    );
  }


  // Days in a row, shown once there is something to lose.
  List<Widget> _buildStreakPill() {
    final days = GameStorage.currentStreak(
      DailyReward.dayNumber(DateTime.now()),
    );
    if (days < 1) return const [];

    return [
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _showStreak(days),
        child: Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: _surface.withValues(alpha: _isDark ? 0.40 : 0.98),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.local_fire_department_rounded,
                color: Color(0xFFFF7A00),
                size: 22,
              ),
              const SizedBox(width: 3),
              Text(
                '$days',
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: _f(AppFontSize.md),
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(width: 7),
    ];
  }

  void _showStreak(int days) {
    VibrationService.tap();

    showDialog<void>(
      context: context,
      builder: (context) => AppDialog(
        icon: Icons.local_fire_department_rounded,
        color: const Color(0xFFFF7A00),
        title: 'streak_title'.trParams({'count': '$days'}),
        message: 'streak_text'.tr,
        actions: [
          SizedBox(
            width: double.infinity,
            child: AppDialog.primary(
              label: 'streak_ok'.tr,
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ],
      ),
    );
  }

  // The coins open the theme shop, where they are spent.
  Widget _buildCoinPill() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _openThemes,
      child: _buildCoinPillBody(),
    );
  }

  Future<void> _openThemes() async {
    VibrationService.tap();

    await Get.to(
      () => const CustomizationScreen(),
      transition: Transition.rightToLeft,
      duration: const Duration(milliseconds: 350),
    );

    if (!mounted) return;

    setState(() => _coinCount = GameStorage.totalCoins());
  }

  Widget _buildCoinPillBody() {
    return Container(
      height: 42,
      padding: const EdgeInsets.only(left: 5, right: 14),
      decoration: BoxDecoration(
        color: _surface.withValues(alpha: _isDark ? 0.40 : 0.98),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFFB52E).withValues(
              alpha: _isDark ? 0.05 : 0.07,
            ),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Premium gold coin icon
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFFFF1B8),
                  Color(0xFFFFC44F),
                  Color(0xFFE58B12),
                ],
              ),
              border: Border.all(
                color: const Color(0xFFFFE7A0),
                width: 0.8,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFFB52E).withValues(alpha: 0.25),
                  blurRadius: 7,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const Center(
              child: Icon(
                Icons.monetization_on_rounded,
                color: Color(0xFF805000),
                size: 21,
              ),
            ),
          ),

          const SizedBox(width: 9),

          // Coin balance
          Text(
            '$_coinCount',
            maxLines: 1,
            style: TextStyle(
              color: _textPrimary,
              fontSize: _f(AppFontSize.lg),
              fontWeight: FontWeight.w900,
              letterSpacing: -0.4,
              height: 1,
              fontFeatures: const [
                FontFeature.tabularFigures(),
              ],
            ),
          ),

          const SizedBox(width: 2),
        ],
      ),
    );
  }

  Widget _glassIconButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _surface.withValues(alpha: _isDark ? 0.40 : 0.96),
        ),
        child: Icon(icon, size: 19, color: _textPrimary),
      ),
    );
  }

  // --------------------------------------------------
  // HEADING
  // --------------------------------------------------

  Widget _buildHeading() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'intro_heading'.tr,
          style: TextStyle(
            color: _textPrimary,
            fontSize: _f(AppFontSize.h1),

            height: 1.07,
            letterSpacing: -1.3,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'intro_subheading'.tr,
          style: TextStyle(
            color: _textSecondary,
            fontSize: _f(AppFontSize.md),
            height: 1.45,
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------
  // CAROUSEL
  // --------------------------------------------------


  Widget _buildCarousel({required double height}) {
    return SizedBox(
      height: height,
      child: PageView.builder(
        controller: _pageController,
        itemCount: _modes.length,
        physics: const BouncingScrollPhysics(
          decelerationRate: ScrollDecelerationRate.fast,
        ),
        onPageChanged: _onPageChanged,
        itemBuilder: (context, index) {
          return AnimatedBuilder(
            animation: _pageController,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 6,
              ),
              child: Column(
                children: [
                  Expanded(
                    child: _buildModeCard(_modes[index], index),
                  ),
                  _buildConnector(_modes[index]),
                  _buildProgressCard(_modes[index], index),
                ],
              ),
            ),
            builder: (context, child) {
              final page = _pageController.hasClients
                  ? (_pageController.page ?? _selectedMode.toDouble())
                  : _selectedMode.toDouble();

              final distance = (page - index).abs().clamp(0.0, 1.0);

              final curved = Curves.easeOutCubic.transform(distance);

              final scale = 1.0 - (curved * 0.045);
              final opacity = 1.0 - (curved * 0.30);

              return RepaintBoundary(
                child: Transform.scale(
                  scale: scale,
                  child: Opacity(
                    opacity: opacity,
                    child: child,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }


  Widget _buildConnector(_GameMode mode) {
    return SizedBox(
      height: 20,
      child: Center(
        child: Container(
          width: 3,
          height: 19,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(3),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                mode.colorDeep.withValues(alpha: 0.9),
                mode.color.withValues(alpha: 0.35),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModeCard(_GameMode mode, int index) {
    final selected = index == _selectedMode;

    return GestureDetector(
      onTap: () => _selectMode(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOutCubic,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [mode.color, mode.colorDeep],
          ),
          border: Border.all(
            color: Colors.white.withValues(alpha: selected ? 0.50 : 0.16),
            width: selected ? 0.5 : 0,
          ),
          boxShadow: selected
              ? [
            BoxShadow(
              color: mode.color.withValues(
                alpha: _isDark ? 0.30 : 0.22,
              ),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ]
              : [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: _isDark ? 0.14 : 0.035,
              ),
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(29),
          child: Stack(
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _MazePainter(
                      color: Colors.white.withValues(alpha: 0.09),
                      cell: 28,
                      seed: index + 4,
                    ),
                  ),
                ),
              ),
              Positioned(
                right: -30,
                bottom: 30,
                child: Icon(
                  mode.icon,
                  size: 190,
                  color: Colors.white.withValues(alpha: 0.12),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 110,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withValues(alpha: 0.18),
                        Colors.white.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                height: 130,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0),
                        Colors.black.withValues(alpha: 0.22),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.20),
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                          ),
                          child: Icon(mode.icon, color: Colors.white, size: 27),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.15),
                              width: 0.8,
                            ),
                          ),
                          child: Text(
                            mode.tagline,
                            // tagline
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: _f(AppFontSize.tiny),
                              letterSpacing: 1.2,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text(
                      mode.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      // mode.title
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: _f(AppFontSize.h2),
                        height: 1.05,
                        letterSpacing: -1,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      mode.subtitle,
                      softWrap: true,
                      textAlign: TextAlign.start,
                      overflow: TextOverflow.visible,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.88),
                        fontSize: _f(AppFontSize.md),
                        height: 1.42,
                      ),
                    ),
                    const Spacer(),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: [
                        for (final feature in mode.features)
                          _featureChip(feature),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.fromLTRB(12, 9, 9, 9),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.15),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(mode.detailIcon, size: 18, color: Colors.white),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              mode.detail,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              // mode.detail
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: _f(AppFontSize.md),
                                letterSpacing: -0.1,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 400),
                            curve: Curves.easeInOutCubic,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? Colors.white
                                  : Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  selected
                                      ? Icons.check_rounded
                                      : Icons.swipe_rounded,
                                  size: 13,
                                  color: selected
                                      ? mode.colorDeep
                                      : Colors.white,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  selected ? 'selected'.tr : 'select'.tr,
                                  style: TextStyle(
                                    color: selected
                                        ? mode.colorDeep
                                        : Colors.white,
                                    // 'Selected' / 'Select'
                                    fontSize: _f(AppFontSize.xs),
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _featureChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.15),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_rounded, size: 12, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: Colors.white,
              fontSize: _f(AppFontSize.xs),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // PROGRESS CARD
  // --------------------------------------------------

  Widget _buildProgressCard(_GameMode mode, int index) {
    final progress = _progressFor(_gameModeAt(index));

    final milestoneLevel = ((progress.currentLevel - 1) ~/ 10 + 1) * 10;
    final levelsToMilestone = milestoneLevel - progress.currentLevel + 1;
    final milestoneProgress = ((10 - levelsToMilestone) / 10).clamp(0.0, 1.0);

    final trackColor = _isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.07);

    return Container(
      constraints: const BoxConstraints(minHeight: 112),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: Color.lerp(_surface, mode.color, _isDark ? 0.10 : 0.045),
        border: Border.all(
          color: mode.color.withValues(alpha: _isDark ? 0.30 : 0.25),
          width: 0.7,
        ),
        boxShadow: [
          BoxShadow(
            color: mode.color.withValues(alpha: _isDark ? 0.09 : 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 310;

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Level progress ring
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: milestoneProgress),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) {
                  return SizedBox(
                    width: compact ? 56 : 62,
                    height: compact ? 56 : 62,
                    child: CustomPaint(
                      painter: _RingPainter(
                        progress: value,
                        color: mode.color,
                        colorDeep: mode.colorDeep,
                        track: trackColor,
                        stroke: 6,
                      ),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${progress.currentLevel}',
                              style: TextStyle(
                                color: _textPrimary,
                                fontSize: _f(AppFontSize.lg),
                                height: 1,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'level'.tr.toUpperCase(),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: _textSecondary,
                                fontSize: _f(AppFontSize.tiny),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),

              SizedBox(width: compact ? 10 : 14),

              // Flexible translated content
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Progress heading and cleared count
                    Wrap(
                      spacing: 6,
                      runSpacing: 3,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'your_progress'.tr.toUpperCase(),
                          softWrap: true,
                          style: TextStyle(
                            color: _textSecondary,
                            fontSize: _f(AppFontSize.sm),
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.3,
                          ),
                        ),
                        Text(
                          'cleared_count'.trParams({
                            'count': '${progress.clearedLevels}',
                          }).toUpperCase(),
                          softWrap: true,
                          style: TextStyle(
                            color: mode.color,
                            fontSize: _f(AppFontSize.xs),
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 7),

                    // Stars earned
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.star_rounded,
                          color: const Color(0xFFFFC857),
                          size: _f(18),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            'stars_earned'.trParams({
                              'count': '${progress.totalStars}',
                            }),
                            softWrap: true,
                            style: TextStyle(
                              color: _textPrimary,
                              fontSize: _f(AppFontSize.md),
                              fontWeight: FontWeight.w900,
                              height: 1.2,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 10),

                    // Animated milestone progress
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: milestoneProgress),
                      duration: const Duration(milliseconds: 900),
                      curve: Curves.easeOutCubic,
                      builder: (context, value, _) {
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Stack(
                            children: [
                              Container(height: 6, color: trackColor),
                              FractionallySizedBox(
                                widthFactor: value,
                                child: Container(
                                  height: 6,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [mode.color, mode.colorDeep],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: 7),

                    // Milestone description
                    Text(
                      (levelsToMilestone == 1
                              ? 'level_to_milestone_one'
                              : 'level_to_milestone_other')
                          .trParams({
                            'count': '$levelsToMilestone',
                            'milestone': '$milestoneLevel',
                          }),
                      softWrap: true,
                      style: TextStyle(
                        color: _textSecondary,
                        fontSize: _f(AppFontSize.xs),
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // --------------------------------------------------
  // BOTTOM START BUTTON
  // --------------------------------------------------

  Widget _buildBottomBar(_GameMode mode) {
    final progress = _progressFor(_selectedGameMode);

    final bool hasPlayed =
        progress.clearedLevels > 0 || progress.currentLevel > 1;

    final String buttonLabel = hasPlayed
        ? 'continue_level'.trParams({'level': '${progress.currentLevel}'})
        : mode.cta;

    final IconData buttonIcon = hasPlayed
        ? Icons.play_circle_outline_rounded
        : mode.ctaIcon;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
      decoration: BoxDecoration(
        color: _bg.withValues(alpha: _isDark ? 0.97 : 0.98),
        border: Border(top: BorderSide(color: _hairline)),
      ),
      child: SizedBox(
        width: double.infinity,
        height: 58,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeInOutCubic,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [mode.color, mode.colorDeep],
            ),
            boxShadow: [
              BoxShadow(
                color: mode.color.withValues(alpha: _isDark ? 0.35 : 0.25),
                blurRadius: 22,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: ElevatedButton(
            onPressed: _startGame,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) {
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.12),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              child: Row(
                key: ValueKey('$_selectedMode-$buttonLabel'),
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(buttonIcon, size: 22),
                  const SizedBox(width: 7),
                  Text(
                    buttonLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: _f(AppFontSize.button),
                      letterSpacing: -0.2,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------
// MAZE TEXTURE PAINTER
// --------------------------------------------------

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

// --------------------------------------------------
// PROGRESS RING PAINTER
// --------------------------------------------------

class _RingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color colorDeep;
  final Color track;
  final double stroke;

  const _RingPainter({
    required this.progress,
    required this.color,
    required this.colorDeep,
    required this.track,
    required this.stroke,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = (math.min(size.width, size.height) - stroke) / 2;
    final arcRect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;

    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0) return;

    final arcPaint = Paint()
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: 3 * math.pi / 2,
        colors: [colorDeep, color, colorDeep],
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(arcRect)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke;

    canvas.drawArc(
      arcRect,
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.progress != progress ||
      old.color != color ||
      old.colorDeep != colorDeep ||
      old.track != track ||
      old.stroke != stroke;
}

// --------------------------------------------------
// PROGRESS MODEL
// --------------------------------------------------

class _ModeProgress {
  final int currentLevel;
  final int clearedLevels;
  final int totalStars;

  const _ModeProgress({
    required this.currentLevel,
    required this.clearedLevels,
    required this.totalStars,
  });
}

// --------------------------------------------------
// GAME MODE MODEL
// --------------------------------------------------

class _GameMode {
  final String titleKey;
  final String taglineKey;
  final String subtitleKey;
  final String detailKey;
  final Map<String, String>? detailParams;
  final IconData detailIcon;
  final IconData icon;
  final Color color;
  final Color colorDeep;
  final List<String> featureKeys;
  final String ctaKey;
  final IconData ctaIcon;

  const _GameMode({
    required this.titleKey,
    required this.taglineKey,
    required this.subtitleKey,
    required this.detailKey,
    this.detailParams,
    required this.detailIcon,
    required this.icon,
    required this.color,
    required this.colorDeep,
    required this.featureKeys,
    required this.ctaKey,
    required this.ctaIcon,
  });

  String get title => titleKey.tr;

  String get tagline => taglineKey.tr;

  String get subtitle => subtitleKey.tr;

  String get detail =>
      detailParams == null ? detailKey.tr : detailKey.trParams(detailParams!);

  List<String> get features => featureKeys.map((k) => k.tr).toList();

  String get cta => ctaKey.tr;
}
