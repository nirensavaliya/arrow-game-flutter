import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../constants/app_font_size.dart';
import '../../controller/game_controller.dart';
import '../../services/ads/ad_config.dart';
import '../../services/ads/banner_ad_service.dart';
import '../../services/ads/native_ad_service.dart';
import '../../services/remote_config_service.dart';
import '../game/game_screen.dart';
import '../../storage/game_storage.dart';

class LevelScreen extends StatefulWidget {
  const LevelScreen({super.key});

  @override
  State<LevelScreen> createState() => _LevelScreenState();
}

class _LevelScreenState extends State<LevelScreen>
    with TickerProviderStateMixin {
  // ───────────────────────── Theme (matches intro screen) ─────────────────

  static const Color _darkBg = Color(0xFF07080F);
  static const Color _darkSurface = Color(0xFF12141F);
  static const Color _darkTextPrimary = Color(0xFFF7F7FC);
  static const Color _darkTextSecondary = Color(0xFF8E92AB);

  static const Color _lightBg = Color(0xFFF4F5FA);
  static const Color _lightSurface = Color(0xFFFFFFFF);
  static const Color _lightTextPrimary = Color(0xFF14162A);
  static const Color _lightTextSecondary = Color(0xFF6F7390);

  static const Color _starGold = Color(0xFFFFBB38);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;

  Color get _bg => _isDark ? _darkBg : _lightBg;

  Color get _surface => _isDark ? _darkSurface : _lightSurface;

  Color get _textPrimary => _isDark ? _darkTextPrimary : _lightTextPrimary;

  Color get _textSecondary =>
      _isDark ? _darkTextSecondary : _lightTextSecondary;

  Color get _hairline => _isDark
      ? Colors.white.withValues(alpha: 0.08)
      : Colors.black.withValues(alpha: 0.07);

  Color get _locked =>
      _isDark ? const Color(0xFF0E1019) : const Color(0xFFEDEFF6);

  // ───────────────────────── Mode look (same colors as intro) ─────────────
  Color get _modeColor {
    switch (_mode) {
      case 'timedChallenge':
        return const Color(0xFFFFB34F);
      case 'speedRun':
        return const Color(0xFF35D68A);
      default:
        return const Color(0xFF8175FF);
    }
  }

  Color get _modeDeep {
    switch (_mode) {
      case 'timedChallenge':
        return const Color(0xFFD9681C);
      case 'speedRun':
        return const Color(0xFF0C7F52);
      default:
        return const Color(0xFF4B3FD1);
    }
  }

  IconData get _modeIcon {
    switch (_mode) {
      case 'timedChallenge':
        return Icons.timer_rounded;
      case 'speedRun':
        return Icons.bolt_rounded;
      default:
        return Icons.explore_rounded;
    }
  }

  String get _modeName {
    switch (_mode) {
      case 'timedChallenge':
        return 'timed_challenge'.tr;
      case 'speedRun':
        return 'speed_run'.tr;
      default:
        return 'normal_mode'.tr;
    }
  }

  late String _mode;

  late final AnimationController _intro;
  late final AnimationController _ambient;
  late final Animation<double> _headerFade;

  // Entrance animation runs only during the first screen frame.
  bool _initialEntranceWindow = true;

  // Prevents an already animated tile from animating again.
  final Set<int> _animatedLevelIndices = {};

  // ───────────────────────── Progression-gated level grid ─────────────────

  // Initially display 500 levels.
  static const int _initialLevelCount = 500;

  // First additional batch unlocks after 10 completed levels.
  static const int _firstUnlockMilestone = 10;

  // First unlock adds 15 levels.
  static const int _firstUnlockBatchSize = 15;

  // After the first unlock, every 10 completed levels adds 10 more.
  static const int _unlockInterval = 10;
  static const int _unlockBatchSize = 10;

  static const int _maximumLevelCount = 1000000000;

  static int _visibleLimitFor(int completedLevels) {
    if (completedLevels < _firstUnlockMilestone) {
      return _initialLevelCount;
    }

    final additionalMilestones =
        (completedLevels - _firstUnlockMilestone) ~/ _unlockInterval;

    final visibleCount =
        _initialLevelCount +
        _firstUnlockBatchSize +
        (additionalMilestones * _unlockBatchSize);

    return visibleCount.clamp(0, _maximumLevelCount);
  }

  late final ScrollController _scrollController;

  // Key on the CURRENT level tile so we can measure its real position.
  final GlobalKey _currentTileKey = GlobalKey();

  // The level list itself, used to measure where the current tile sits in it.
  final GlobalKey _listKey = GlobalKey();

  // Stops auto-centering as soon as the player scrolls by hand.
  bool _userScrolled = false;

  // Rough height of one native ad (only used for the first guess).
  static const double _estimatedAdHeight = 280;

  // Hero card + top spacing above the grid.
  static const double _headerOffset = 230;

  /// First guess of where the current level is, so the grid is built
  /// near it on the very first frame (no flash of the first 10 levels).
  double _estimatedOffsetFor(int level, double screenW, double screenH) {
    final tileW = (screenW - 20 - 18) / 3;
    final tileH = tileW / 0.95; // childAspectRatio
    final rowStride = tileH + 9;

    final idx = level - 1;
    final every = RemoteConfigService.instance.nativeEveryLevel;
    final showAds = AdConfig.nativeEnabled && every > 0;

    double y;
    if (!showAds) {
      y = (idx ~/ 3) * rowStride;
    } else {
      final block = idx ~/ every;
      final inBlock = idx % every;
      final rowsPerBlock = (every + 2) ~/ 3;
      final blockHeight = rowsPerBlock * rowStride + 9 + _estimatedAdHeight + 9;
      y = block * blockHeight + (inBlock ~/ 3) * rowStride;
    }

    final viewportH = screenH - 160;
    return math.max(0, _headerOffset + y + tileH / 2 - viewportH / 2);
  }

  /// Centers the current tile instantly (no animation).
  /// Re-checks a few times because native ads load later and push content down.
  Future<void> _centerCurrentLevel() async {
    int stableChecks = 0;

    for (var i = 0; i < 8; i++) {
      if (i == 0) {
        // Wait for the first frame to finish instead of a fixed delay.
        await WidgetsBinding.instance.endOfFrame;
      } else {
        await Future.delayed(const Duration(milliseconds: 250));
      }

      if (!mounted || _userScrolled || !_scrollController.hasClients) return;

      final ctx = _currentTileKey.currentContext;

      // Tile not built yet -> jump near it so it gets built, then retry.
      if (ctx == null) {
        final size = MediaQuery.of(context).size;
        final guess = _estimatedOffsetFor(
          _unlockedLevel,
          size.width,
          size.height,
        );
        _scrollController.jumpTo(
          guess.clamp(0.0, _scrollController.position.maxScrollExtent),
        );
        continue;
      }

      final box = ctx.findRenderObject();
      if (box is! RenderBox || !box.attached) continue;

      // Measured against the whole list. With ads the tiles sit in small inner
      // grids, so asking for the nearest viewport gives the wrong offset.
      final list = _listKey.currentContext?.findRenderObject();
      if (list is! RenderBox || !list.attached) continue;

      final tileCenter = box
          .localToGlobal(Offset(0, box.size.height / 2), ancestor: list)
          .dy;

      final target =
          (_scrollController.offset + tileCenter - list.size.height / 2).clamp(
            _scrollController.position.minScrollExtent,
            _scrollController.position.maxScrollExtent,
          );

      final diff = (target - _scrollController.offset).abs();

      if (diff < 4) {
        // Centered. Stop once it stayed centered twice (ads settled).
        if (++stableChecks >= 2) return;
        continue;
      }

      stableChecks = 0;

      // Instant jump, no animation.
      _scrollController.jumpTo(target);
    }
  }

  // ───────────────────────── Lifecycle ─────────────────────────
  @override
  void initState() {
    super.initState();

    _mode = _readMode();

    // Start already near the current level (first frame, no jump visible).
    final view = PlatformDispatcher.instance.views.first;
    final screenW = view.physicalSize.width / view.devicePixelRatio;
    final screenH = view.physicalSize.height / view.devicePixelRatio;

    _scrollController = ScrollController(
      initialScrollOffset: _estimatedOffsetFor(
        _unlockedLevel,
        screenW,
        screenH,
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _initialEntranceWindow = false;
      _centerCurrentLevel();
    });

    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );

    _ambient = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    )..repeat(reverse: true);

    final curve = CurvedAnimation(parent: _intro, curve: Curves.easeOutCubic);
    _headerFade = Tween<double>(begin: 0, end: 1).animate(curve);

    _intro.forward();
  }

  @override
  void dispose() {
    _scrollController.dispose();

    _intro.dispose();
    _ambient.dispose();
    super.dispose();
  }

  // ───────────────────────── Game mode ─────────────────────────
  String _readMode() {
    final args = Get.arguments;

    if (args is Map && args['mode'] is String) {
      final requestedMode = args['mode'] as String;

      const supportedModes = {'normal', 'timedChallenge', 'speedRun'};

      if (supportedModes.contains(requestedMode)) {
        return requestedMode;
      }
    }

    return 'normal';
  }

  int get _unlockedLevel {
    return GameStorage.unlockedLevel(_mode).clamp(1, 1000000000).toInt();
  }

  int get _totalStars {
    final stars = GameStorage.loadLevelStars(_mode);
    var total = 0;

    for (final entry in stars.entries) {
      final level = int.tryParse(entry.key);
      if (level != null && level < _unlockedLevel) {
        total += entry.value;
      }
    }

    return total;
  }

  // ───────────────────────── Open level ─────────────────────────
  Future<void> _openLevel(int level) async {
    if (!GameStorage.isLevelUnlocked(_mode, level)) {
      HapticFeedback.heavyImpact();

      Get.snackbar(
        'level_locked'.tr,
        'level_locked_message'.tr,
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: _surface,
        colorText: _textPrimary,
        margin: const EdgeInsets.all(16),
        borderRadius: 16,
        icon: Icon(Icons.lock_rounded, color: _textSecondary),
      );

      return;
    }

    HapticFeedback.selectionClick();

    await Get.to(
      () => const GameScreen(),
      arguments: {'level': level, 'mode': _mode},
      transition: Transition.rightToLeft,
      duration: const Duration(milliseconds: 350),
    );

    // Progress may have changed while playing. Rebuilding recomputes the
    // visible level limit, so a newly unlocked batch appears at the end of
    // the list without moving the scroll position.
    if (mounted) {
      setState(() {});
    }
  }

  double _fs(double size) => AppFontSize.s(context, size);

  // ───────────────────────── Build ─────────────────────────
  @override
  Widget build(BuildContext context) {
    final unlocked = _unlockedLevel;
    final c = Get.find<GameController>();
    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        children: [
          Positioned.fill(child: _buildBackground()),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 5, 0, 0),
              child: Column(
                children: [
                  FadeTransition(opacity: _headerFade, child: _topBar()),
                  const SizedBox(height: 10),
                  Expanded(
                    key: _listKey,
                    child: NotificationListener<ScrollStartNotification>(
                      onNotification: (n) {
                        if (n.dragDetails != null) _userScrolled = true;
                        return false;
                      },
                      child: CustomScrollView(
                        controller: _scrollController,
                        key: PageStorageKey<String>('levels-scroll-$_mode'),
                        physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        slivers: [
                          SliverToBoxAdapter(
                            child: FadeTransition(
                              opacity: _headerFade,
                              child: _journeySummary(unlocked),
                            ),
                          ),
                          const SliverToBoxAdapter(child: SizedBox(height: 10)),
                          _levelList(unlocked),
                          _unlockFooter(unlocked),
                        ],
                      ),
                    ),
                  ),
                  // Banner ad at the very bottom
                  if (c.canShowBanner)
                    // Kept above the system navigation bar, so a swipe or
                    // a button press there cannot hit the ad.
                    const SafeArea(
                      top: false,
                      child: BannerAdService(placement: 'level'),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ───────────────────────── Background ─────────────────────────
  Widget _buildBackground() {
    return AnimatedBuilder(
      animation: _ambient,
      builder: (context, _) {
        final drift = math.sin(_ambient.value * math.pi) * 22;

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
                child: Container(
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
                child: Container(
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

  // ───────────────────────── Header ─────────────────────────
  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
      child: Row(
        children: [
          _backButton(),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'level_journey'.tr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: _fs(AppFontSize.title), // 20 (was 21)
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.7,
                  ),
                ),
                Row(
                  children: [
                    Icon(_modeIcon, size: 12, color: _modeColor),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        _modeName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _textSecondary,
                          fontSize: _fs(AppFontSize.sm), // 11.5
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          _starCounter(),
        ],
      ),
    );
  }

  Widget _backButton() {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        Get.back();
      },
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _surface.withValues(alpha: _isDark ? 0.82 : 0.96),
        ),
        child: Icon(
          Icons.arrow_back_ios_new_rounded,
          size: 18,
          color: _textPrimary,
        ),
      ),
    );
  }

  Widget _starCounter() {
    return Container(
      height: 40,
      padding: const EdgeInsets.fromLTRB(5, 0, 13, 0),
      decoration: BoxDecoration(
        color: _surface.withValues(alpha: _isDark ? 0.75 : 0.95),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.star_rounded,
            color: CupertinoColors.systemYellow,
            size: 26,
          ),
          const SizedBox(width: 8),
          Text(
            '$_totalStars',
            style: TextStyle(
              color: _textPrimary,
              fontSize: _fs(AppFontSize.lg), // 14
              letterSpacing: -0.2,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  // ───────────────────────── Journey summary (hero card) ─────────────────
  Widget _journeySummary(int unlocked) {
    final completedLevels = unlocked - 1;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_modeColor, _modeDeep],
          ),
          boxShadow: [
            BoxShadow(
              color: _modeColor.withValues(alpha: _isDark ? 0.25 : 0.25),
              blurRadius: 30,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(29),
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _MazePainter(
                    color: Colors.white.withValues(alpha: 0.09),
                    cell: 28,
                    seed: 6,
                  ),
                ),
              ),
              Positioned(
                right: -26,
                bottom: -30,
                child: Icon(
                  _modeIcon,
                  size: 170,
                  color: Colors.white.withValues(alpha: 0.13),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.20),
                            borderRadius: BorderRadius.circular(17),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.20),
                            ),
                          ),
                          child: const Icon(
                            Icons.route_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'your_adventure'.tr,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: _fs(AppFontSize.xl + 2),
                                  letterSpacing: -0.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'levels_completed'.trParams({
                                  'count': '$completedLevels',
                                }),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.86),
                                  fontSize: _fs(12),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '∞',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: _fs(34),
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      height: 6,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: 1,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _summaryChip(
                          Icons.check_circle_rounded,
                          'completed_count'.trParams({
                            'count': '$completedLevels',
                          }),
                        ),
                        _summaryChip(
                          Icons.star_rounded,
                          'stars_count'.trParams({'count': '$_totalStars'}),
                        ),
                        _summaryChip(
                          Icons.play_arrow_rounded,
                          'level_number'.trParams({'level': '$unlocked'}),
                        ),
                      ],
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

  Widget _summaryChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.20),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.20),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 23,
            height: 23,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Icon(icon, size: 14, color: Colors.white),
          ),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white,
                fontSize: _fs(AppFontSize.xs),
                fontWeight: FontWeight.w800,
                letterSpacing: 0.1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ───────────────────────── Level list ─────────────────────────
  Widget _levelList(int unlocked) {
    final completed = unlocked - 1;
    final visibleCount = _visibleLimitFor(completed);

    // 0 = never (Remote Config: native_every_levels, clamped 0..12)
    final every = RemoteConfigService.instance.nativeEveryLevel;
    final showAds = AdConfig.nativeEnabled && every > 0;

    const gridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 3,
      crossAxisSpacing: 9,
      mainAxisSpacing: 9,
      childAspectRatio: 0.95,
    );

    // No ads -> original lazy grid, unchanged.
    if (!showAds) {
      return SliverPadding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
        sliver: SliverGrid(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final level = index + 1;
              return _animatedLevelTile(
                index: index,
                child: _levelTile(level, unlocked),
              );
            },
            childCount: visibleCount,
            addAutomaticKeepAlives: false,
            addRepaintBoundaries: true,
          ),
          gridDelegate: gridDelegate,
        ),
      );
    }
    // With ads -> the list is split into blocks of `every` levels.
    // Each block is a small grid; a full-width ad follows it.
    final blockCount = (visibleCount + every - 1) ~/ every;

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, block) {
            final startLevel = block * every + 1;
            final endLevel = math.min(startLevel + every - 1, visibleCount);
            final count = endLevel - startLevel + 1;

            // Ad only after a full block, and only if more levels follow.
            final showAdAfter = count == every && endLevel < visibleCount;

            return _KeepAliveLevelBlock(
              key: ValueKey('$_mode-level-block-$block'),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GridView.builder(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: gridDelegate,
                    itemCount: count,
                    itemBuilder: (context, i) {
                      final level = startLevel + i; // real level number
                      return _animatedLevelTile(
                        index: level - 1,
                        child: _levelTile(level, unlocked),
                      );
                    },
                  ),
                  if (showAdAfter) ...[
                    const SizedBox(height: 9),
                    NativeAdService(
                      key: ValueKey('$_mode-native-$block'),
                      placement: 'level-$_mode-$block',
                      accent: _modeColor,
                      isDark: _isDark,
                      surface: _surface,
                      textPrimary: _textPrimary,
                      textSecondary: _textSecondary,
                    ),
                  ],
                  if (endLevel < visibleCount) const SizedBox(height: 9),
                ],
              ),
            );
          },
          childCount: blockCount,
          addAutomaticKeepAlives: false,
          addRepaintBoundaries: true,
        ),
      ),
    );
  }
  /// Shown under the last visible level. Tells the player how many more
  /// levels must be completed before the next batch appears.
  Widget _unlockFooter(int unlocked) {
    final completed = unlocked - 1;
    final visibleCount = _visibleLimitFor(completed);

    if (visibleCount >= _maximumLevelCount) {
      return const SliverToBoxAdapter(child: SizedBox(height: 30));
    }
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 16, 10, 30),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          decoration: BoxDecoration(
            color: _surface.withValues(alpha: _isDark ? 0.75 : 0.95),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(
              color: _modeColor.withValues(alpha: _isDark ? 0.30 : 0.28),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(15),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [_modeColor, _modeDeep],
                      ),
                    ),
                    child: const Icon(
                      Icons.lock_open_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'unlock_more_levels'.tr,
                          style: TextStyle(
                            color: _textPrimary,
                            fontSize: _fs(AppFontSize.lg),
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.2,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ───────────────────────── Level tile ─────────────────────────
  Widget _levelTile(int level, int unlocked) {
    final isUnlocked = level <= unlocked;
    final isCompleted = level < unlocked;
    final isCurrent = level == unlocked;

    final earnedStars = GameStorage.starsForLevel(_mode, level);

    final muted = _textSecondary.withValues(alpha: isUnlocked ? 0.75 : 0.42);

    final radius = BorderRadius.circular(21);
    final BoxDecoration decoration;
    if (isCurrent) {
      decoration = BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_modeColor.withValues(alpha: 0.95), _modeDeep],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.30)),
        boxShadow: [
          BoxShadow(
            color: _modeColor.withValues(alpha: 0.20),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      );
    } else {
      decoration = BoxDecoration(
        borderRadius: radius,
        color: isCompleted
            ? _surface.withValues(alpha: _isDark ? 0.88 : 0.96)
            : _locked.withValues(alpha: 0.92),
        border: Border.all(
          color: isCompleted ? _modeColor.withValues(alpha: 0.16) : _hairline,
        ),
      );
    }
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: () => _openLevel(level),
        splashColor: _modeColor.withValues(alpha: 0.12),
        child: Ink(
          padding: const EdgeInsets.fromLTRB(9, 9, 9, 8),
          decoration: decoration,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Status pills
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: isCurrent
                          ? Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.19),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.18),
                                ),
                              ),
                              child: Text(
                                'current'.tr,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: _fs(AppFontSize.tiny - 1),
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            )
                          : isCompleted
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Expanded(
                                  child: Text(
                                    'completed'.tr,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: _modeColor,
                                      fontSize: _fs(AppFontSize.tiny),
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.verified_rounded,
                                  size: 18,
                                  color: _modeColor,
                                ),
                              ],
                            )
                          : Text(
                              'level'.tr,
                              style: TextStyle(
                                color: muted,
                                fontSize: _fs(AppFontSize.tiny),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),

                  if (isCurrent)
                    Container(
                      width: 25,
                      height: 25,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.19),
                        borderRadius: BorderRadius.circular(50),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.10),
                        ),
                      ),
                      child: Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    )
                  else if (!isCompleted)
                    Icon(Icons.lock_rounded, color: muted, size: 18),
                ],
              ),

              // Level number
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '$level',
                      style: TextStyle(
                        color: !isUnlocked
                            ? muted
                            : isCurrent
                            ? Colors.white
                            : _textPrimary,
                        fontSize: _fs(36),
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1.8,
                        height: 1,
                      ),
                    ),
                  ),
                ),
              ),

              // Bottom stars / locked pill
              SizedBox(
                height: 20,
                child: isUnlocked
                    ? Center(child: _stars(earnedStars, onGradient: isCurrent))
                    : Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: _textSecondary.withValues(alpha: 0.07),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'not_unlocked'.tr,
                            style: TextStyle(
                              color: muted,
                              fontSize: _fs(AppFontSize.tiny),
                              fontWeight: FontWeight.w700,
                            ),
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

  // ───────────────────────── Stars ─────────────────────────
  Widget _stars(int earned, {bool onGradient = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        final isEarned = index < earned;

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 0.5),
          child: Icon(
            isEarned ? Icons.star_rounded : Icons.star_outline_rounded,
            size: 14,
            color: isEarned
                ? (onGradient ? Colors.white : _starGold)
                : (onGradient
                      ? Colors.white.withValues(alpha: 0.38)
                      : _textSecondary.withValues(alpha: 0.26)),
          ),
        );
      }),
    );
  }

  // ───────────────────────── Animated tile ─────────────────────────
  Widget _animatedLevelTile({required int index, required Widget child}) {
    // Attach the key to the CURRENT level tile only (index = level - 1),
    // so _centerCurrentLevel() can measure its real position.
    if (index + 1 == _unlockedLevel) {
      child = KeyedSubtree(key: _currentTileKey, child: child);
    }
    // Never animate tiles created during scrolling.
    if (!_initialEntranceWindow) {
      return child;
    }
    // Never replay an animation for an existing level.
    if (!_animatedLevelIndices.add(index)) {
      return child;
    }
    return _StaggeredLevelEntry(
      key: ValueKey('$_mode-level-$index'),
      index: index,
      child: child,
    );
  }
}

// ───────────────────────── Maze texture painter ─────────────────────────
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

// ───────────────────────── One-time tile entrance ─────────────────────────
class _StaggeredLevelEntry extends StatefulWidget {
  final int index;
  final Widget child;

  const _StaggeredLevelEntry({
    super.key,
    required this.index,
    required this.child,
  });

  @override
  State<_StaggeredLevelEntry> createState() => _StaggeredLevelEntryState();
}

class _StaggeredLevelEntryState extends State<_StaggeredLevelEntry>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );

    final curve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );

    _opacity = Tween<double>(begin: 0, end: 1).animate(curve);

    _slide = Tween<Offset>(
      begin: const Offset(0, 0.035),
      end: Offset.zero,
    ).animate(curve);

    // Small row-based stagger.
    final delay = (widget.index ~/ 3) * 25;

    if (delay == 0) {
      _controller.forward();
    } else {
      Future.delayed(Duration(milliseconds: delay), () {
        if (mounted) {
          _controller.forward();
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: FadeTransition(
        opacity: _opacity,
        child: SlideTransition(position: _slide, child: widget.child),
      ),
    );
  }
}

// ───────────────────────── Keep level blocks alive ─────────────────────────
class _KeepAliveLevelBlock extends StatefulWidget {
  final Widget child;

  const _KeepAliveLevelBlock({
    super.key,
    required this.child,
  });

  @override
  State<_KeepAliveLevelBlock> createState() =>
      _KeepAliveLevelBlockState();
}

class _KeepAliveLevelBlockState extends State<_KeepAliveLevelBlock>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}