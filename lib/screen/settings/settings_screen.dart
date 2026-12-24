import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../constants/app_assets.dart';
import '../../constants/app_font_size.dart';
import '../../controller/app_language_controller.dart';
import '../../controller/game_controller.dart';
import '../../controller/theme_controller.dart';
import '../../modes/game_mode.dart';
import '../../services/ads/banner_ad_service.dart';
import '../../services/notification_service.dart';
import '../../services/remote_config_service.dart';
import '../../storage/game_storage.dart';
import '../../storage/settings_storage.dart';
import '../../services/vibration_service.dart';
import '../../widgets/app_switch.dart';
import '../../widgets/round_button.dart';
import '../customization/customization_screen.dart';
import '../../language/language_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const Color _accent = Color(0xFF8175FF);
  static const Color _accentDeep = Color(0xFF4B3FD1);
  static const Color _red = Color(0xFFFF4D5E);

  static const Color _darkBg = Color(0xFF07080F);
  static const Color _darkSurface = Color(0xFF12141F);
  static const Color _darkTextPrimary = Color(0xFFF7F7FC);
  static const Color _darkTextSecondary = Color(0xFF8E92AB);

  static const Color _lightBg = Color(0xFFF4F5FA);
  static const Color _lightSurface = Color(0xFFFFFFFF);
  static const Color _lightTextPrimary = Color(0xFF14162A);
  static const Color _lightTextSecondary = Color(0xFF6F7390);

  bool _soundEnabled = true;
  bool _systemTapSoundEnabled = true;
  bool _vibrationEnabled = true;
  bool _reminderEnabled = false;
  bool _darkModeEnabled = false;
  bool _isResetting = false;
  String _defaultMode = 'Normal Mode';

  String _modeLabel(String mode) {
    switch (mode) {
      case 'Timed Challenge':
        return 'timed_challenge'.tr;
      case 'Speed Run':
        return 'speed_run'.tr;
      default:
        return 'normal_mode'.tr;
    }
  }

  // Actual installed app version.
  String _appVersion = 'Loading...';

  late final AnimationController _ambient;

  ThemeController get _themeController => Get.find<ThemeController>();

  bool get _isDark => _themeController.isDarkMode.value;

  Color get _ink => _isDark ? _darkTextPrimary : _lightTextPrimary;

  Color get _muted => _isDark ? _darkTextSecondary : _lightTextSecondary;

  Color get _background => _isDark ? _darkBg : _lightBg;

  Color get _surface => _isDark ? _darkSurface : _lightSurface;

  Color get _dividerColor => _isDark
      ? Colors.white.withValues(alpha: 0.07)
      : Colors.black.withValues(alpha: 0.065);

  Color get _cardBorder => _isDark
      ? Colors.white.withValues(alpha: 0.08)
      : Colors.black.withValues(alpha: 0.055);

  Color get _dialogOptionColor =>
      _isDark ? const Color(0xFF1B1E2C) : const Color(0xFFF3F4FA);


  @override
  void initState() {
    super.initState();

    _loadSettings();
    _loadAppVersion();

    _ambient = AnimationController(
      vsync: Navigator.of(context),
      duration: const Duration(seconds: 7),
    );
  }

  void _loadSettings() {
    _soundEnabled = SettingsStorage.getSoundEnabled();
    _systemTapSoundEnabled = SettingsStorage.getSystemTapSoundEnabled();
    _vibrationEnabled = SettingsStorage.getVibrationEnabled();
    _reminderEnabled = GameStorage.isReminderEnabled();
    _darkModeEnabled = SettingsStorage.getDarkModeEnabled();
    _defaultMode = SettingsStorage.getDefaultGameMode();
  }

  // Load actual installed app version and build number.
  Future<void> _loadAppVersion() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();

      if (!mounted) return;

      setState(() {
        _appVersion = 'Version ${packageInfo.version}';
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _appVersion = 'Version unavailable';
      });
    }
  }

  Future<void> _openPrivacyPolicy() async {
    final Uri url = Uri.parse('https://arrow-escape-app.netlify.app/privacy');

    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      _showSnackbar(
        'Unable to Open',
        'Could not open Privacy Policy. Please try again.',
      );
    }
  }

  @override
  void dispose() {
    _ambient.dispose();
    super.dispose();
  }

  double _fs(double size) => AppFontSize.s(context, size);

  @override
  Widget build(BuildContext context) {
    final c = Get.find<GameController>();

    return Obx(() {
      return Scaffold(
        backgroundColor: _background,
        body: Stack(
          children: [
            Positioned.fill(child: _buildBackground()),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
                    child: _buildAppBar(),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(18, 26, 18, 35),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // GAMEPLAY
                          _sectionTitle(
                            'gameplay'.tr,
                            Icons.sports_esports_rounded,
                          ),

                          const SizedBox(height: 10),

                          _buildSwitchTile(
                            icon: AppAssets.sound,
                            iconColor: const Color(0xFF8175FF),
                            title: 'sound_effects'.tr,
                            subtitle: 'sound_effects_subtitle'.tr,
                            value: _soundEnabled,
                            onChanged: (value) async {
                              setState(() => _soundEnabled = value);
                              await SettingsStorage.setSoundEnabled(value);
                            },
                          ),

                          _buildSwitchTile(
                            icon: AppAssets.systemTap,
                            iconColor: const Color(0xFFFFB34F),
                            title: 'system_tap_sound'.tr,
                            subtitle: 'system_tap_subtitle'.tr,
                            value: _systemTapSoundEnabled,
                            onChanged: (value) async {
                              setState(() => _systemTapSoundEnabled = value);
                              await SettingsStorage.setSystemTapSoundEnabled(
                                value,
                              );
                            },
                          ),

                          _buildSwitchTile(
                            icon: AppAssets.vibration,
                            iconColor: const Color(0xFF35D68A),
                            title: 'vibration'.tr,
                            subtitle: 'vibration_subtitle'.tr,
                            value: _vibrationEnabled,
                            onChanged: (value) async {
                              setState(() => _vibrationEnabled = value);
                              await SettingsStorage.setVibrationEnabled(value);
                            },
                          ),

                          if (RemoteConfigService.instance.dailyPuzzleEnabled)
                            _buildSwitchTile(
                              iconData: Icons.notifications_active_rounded,
                              iconColor: const Color(0xFFFF7A8A),
                              title: 'reminder_title'.tr,
                              subtitle: 'reminder_subtitle'.tr,
                              value: _reminderEnabled,
                              onChanged: _setReminder,
                            ),

                          _buildActionTile(
                            icon: AppAssets.defaultGame,
                            iconColor: const Color(0xFF6D9FFF),
                            title: 'default_game_mode'.tr,
                            subtitle: _modeLabel(_defaultMode),
                            onTap: _showGameModeDialog,
                          ),

                          const SizedBox(height: 16),

                          _buildCustomizationCard(),

                          const SizedBox(height: 16),

                          // PREFERENCES
                          _sectionTitle('preferences'.tr, Icons.tune_rounded),

                          const SizedBox(height: 10),

                          _buildSwitchTile(
                            icon: _isDark
                                ? AppAssets.darkMode
                                : AppAssets.lightMode,
                            iconColor: const Color(0xFF8175FF),
                            title: 'dark_mode'.tr,
                            subtitle: 'dark_mode_subtitle'.tr,
                            value: _darkModeEnabled,
                            onChanged: (value) async {
                              setState(() => _darkModeEnabled = value);
                              await _themeController.toggleTheme(value);
                            },
                          ),

                          _buildActionTile(
                            icon: AppAssets.translation,
                            iconColor: const Color(0xFF39BDEB),
                            title: 'language'.tr,
                            subtitle: Get.find<AppLanguageController>()
                                .selectedLanguageName,
                            onTap: () => Get.to(
                              () => const LanguageScreen(),
                              transition: Transition.rightToLeft,
                              duration: const Duration(milliseconds: 350),
                            ),
                          ),

                          _buildActionTile(
                            icon: AppAssets.resetProgress,
                            iconColor: const Color(0xFFF06470),
                            title: 'reset_progress'.tr,
                            subtitle: 'reset_progress_subtitle'.tr,
                            onTap: _confirmReset,
                            danger: true,
                          ),

                          const SizedBox(height: 16),

                          // ABOUT
                          _sectionTitle('about'.tr, Icons.info_outline_rounded),

                          const SizedBox(height: 10),

                          _buildActionTile(
                            icon: AppAssets.privacy,
                            iconColor: const Color(0xFF35D68A),
                            title: 'privacy_policy'.tr,
                            subtitle: 'privacy_subtitle'.tr,
                            onTap: _openPrivacyPolicy,
                          ),

                          _buildActionTile(
                            icon: AppAssets.about,
                            iconColor: const Color(0xFF8294B5),
                            title: 'app_version'.tr,
                            subtitle: _appVersion,
                            showArrow: false,
                            onTap: () {},
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Banner ad at the very bottom
                  if (c.canShowBanner)
                    const Padding(
                      padding: EdgeInsets.only(top: 0),
                      child: BannerAdService(placement: 'settings'),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  // --------------------------------------------------
  // BACKGROUND - MATCH INTRO SCREEN
  // --------------------------------------------------

  Widget _buildBackground() {
    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _SettingsMazePainter(
              color: (_isDark ? Colors.white : Colors.black).withValues(
                alpha: _isDark ? 0.03 : 0.035,
              ),
            ),
          ),
        ),
        Positioned(
          top: -150,
          right: -120,
          child: Container(
            width: 360,
            height: 360,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  _accent.withValues(alpha: _isDark ? 0.24 : 0.13),
                  _accent.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          bottom: -150,
          left: -150,
          child: Container(
            width: 340,
            height: 340,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  _accentDeep.withValues(alpha: _isDark ? 0.16 : 0.08),
                  _accentDeep.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------
  // APP BAR
  // --------------------------------------------------

  Widget _buildAppBar() {
    return Row(
      children: [
        RoundButton(
          icon: Icons.arrow_back_rounded,
          size: 44,
          iconSize: 21,
          radius: 15,
          onTap: () {
            SettingsStorage.playSystemTapSound();
            VibrationService.tap();
            Get.back();
          },
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'settings'.tr,
                style: TextStyle(
                  color: _ink,
                  fontSize: _fs(23),
                  letterSpacing: -0.7,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                'customize_experience'.tr,
                style: TextStyle(
                  color: _muted,
                  fontSize: _fs(AppFontSize.xs + 0.5),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------
  // SECTION TITLE
  // --------------------------------------------------

  Widget _sectionTitle(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(left: 3),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: _accent.withValues(alpha: _isDark ? 0.16 : 0.09),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: _accent, size: 17),
          ),
          const SizedBox(width: 10),
          Text(
            title,
            style: TextStyle(
              color: _ink,
              fontSize: _fs(AppFontSize.xl),
              letterSpacing: -0.3,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // CUSTOMIZATION CARD
  // --------------------------------------------------
  Widget _buildCustomizationCard() {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Color.lerp(_surface, _accent, _isDark ? 0.12 : 0.055),
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: _accent.withValues(alpha: 0.28)),
        boxShadow: [
          BoxShadow(
            color: _accent.withValues(alpha: _isDark ? 0.12 : 0.07),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFE1D9FF), Color(0xFFB7A5FF)],
                  ),
                ),
                child: const Icon(
                  Icons.palette_rounded,
                  color: Color(0xFF5540D5),
                  size: 27,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      children: [
                        Text(
                          'themes_card_title'.tr,
                          style: TextStyle(
                            color: _ink,
                            fontSize: _fs(AppFontSize.md),
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.3,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF35C982),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'NEW',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: _fs(8),
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'themes_card_subtitle'.tr,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _muted,
                        fontSize: _fs(AppFontSize.xs),
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 5),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () async {
                    await SettingsStorage.playSystemTapSound();
                    VibrationService.tap();
                    Get.to(
                      () => const CustomizationScreen(),
                      transition: Transition.rightToLeft,
                      duration: const Duration(milliseconds: 350),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: _isDark
                          ? _accent.withValues(alpha: 0.20)
                          : Colors.white.withValues(alpha: 0.90),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _accent.withValues(alpha: 0.20),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'themes_card_button'.tr,
                          style: TextStyle(
                            color: _isDark
                                ? const Color(0xFFAFA3FF)
                                : _accentDeep,
                            fontSize: _fs(10),
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(width: 3),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 13,
                          color: _isDark
                              ? const Color(0xFFAFA3FF)
                              : _accentDeep,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // SWITCH TILE
  Future<void> _setReminder(bool value) async {
    setState(() => _reminderEnabled = value);

    if (!value) {
      await NotificationService.instance.disable();
      return;
    }

    final granted = await NotificationService.instance.enable();
    if (!mounted || granted) return;

    setState(() => _reminderEnabled = false);
    _showSnackbar('reminder_title'.tr, 'reminder_blocked'.tr);
  }

  Widget _buildSwitchTile({
    String? icon,
    IconData? iconData,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: _isDark
              ? const Color(0xFF151824).withValues(alpha: 0.75)
              : Colors.white.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: _isDark
                ? Colors.white.withValues(alpha: 0.055)
                : const Color(0xFFE9EBF2),
          ),
        ),
        child: Row(
          children: [
            _buildIconBox(icon, iconColor, iconData: iconData),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _ink,
                      fontSize: _fs(AppFontSize.lg),
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _muted,
                      fontSize: _fs(AppFontSize.xs + 0.5),
                      fontWeight: FontWeight.w500,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            AppSwitch(
              value: value,
              onChanged: (newValue) {
                // Update setting immediately.
                onChanged(newValue);

                // Do not wait for feedback before updating the UI.
                SettingsStorage.playSystemTapSound();
                VibrationService.tap();
              },
            ),
          ],
        ),
      ),
    );
  }

  // ACTION TILE
  Widget _buildActionTile({
    required String icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool showArrow = true,
    bool danger = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () async {
            await SettingsStorage.playSystemTapSound();
            VibrationService.tap();
            onTap();
          },
          splashColor: iconColor.withValues(alpha: 0.08),
          highlightColor: iconColor.withValues(alpha: 0.04),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: _isDark
                  ? const Color(0xFF151824).withValues(alpha: 0.75)
                  : Colors.white.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(19),
              border: Border.all(
                color: _isDark
                    ? Colors.white.withValues(alpha: 0.055)
                    : const Color(0xFFE9EBF2),
              ),
            ),
            child: Row(
              children: [
                _buildIconBox(icon, iconColor),
                const SizedBox(width: 13),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: danger ? _red : _ink,
                          fontSize: _fs(AppFontSize.lg),
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 2),

                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _muted,
                          fontSize: _fs(AppFontSize.xs + 0.5),
                          fontWeight: FontWeight.w500,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),

                if (showArrow) ...[
                  const SizedBox(width: 8),
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: _isDark
                          ? Colors.white.withValues(alpha: 0.06)
                          : const Color(0xFFF2F3F8),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      color: danger ? _red.withValues(alpha: 0.75) : _muted,
                      size: 20,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ICON BOX
  Widget _buildIconBox(String? assetPath, Color color, {IconData? iconData}) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: 45,
      height: 45,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: _isDark ? 0.30 : 0.13),
            color.withValues(alpha: _isDark ? 0.15 : 0.055),
          ],
        ),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: color.withValues(alpha: 0.05)),
      ),
      child: assetPath == null
          ? Icon(iconData, color: color, size: 23)
          : Image.asset(
        assetPath,
        fit: BoxFit.contain,
        color: color,
        errorBuilder: (context, error, stackTrace) {
          return Icon(
            Icons.image_not_supported_outlined,
            color: color,
            size: 24,
          );
        },
      ),
    );
  }

  // DEFAULT GAME MODE DIALOG
  void _showGameModeDialog() {
    final modes = ['normal_mode', 'timed_challenge', 'speed_run'];

    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 25),
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: _cardBorder.withValues(alpha: 0.05)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: _isDark ? 0.30 : 0.10),
                  blurRadius: 35,
                  offset: const Offset(0, 16),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: _accent.withValues(alpha: 0.13),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: const Icon(
                        Icons.sports_esports_rounded,
                        color: _accent,
                        size: 23,
                      ),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'default_game_mode'.tr,
                            style: TextStyle(
                              color: _ink,
                              fontSize: _fs(19),
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Choose how you want to play',
                            style: TextStyle(
                              color: _muted,
                              fontSize: _fs(12),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 23),

                ...modes.map((modeKey) {
                  final mode = modeKey.tr;

                  final storageValue = modeKey == 'normal_mode'
                      ? 'Normal Mode'
                      : modeKey == 'timed_challenge'
                      ? 'Timed Challenge'
                      : 'Speed Run';

                  final selected =
                      _defaultMode == storageValue ||
                      (_defaultMode == 'Normal Mode' &&
                          modeKey == 'normal_mode');

                  final Color modeColor = modeKey == 'normal_mode'
                      ? _accent
                      : modeKey == 'timed_challenge'
                      ? const Color(0xFFFFB34F)
                      : const Color(0xFF35D68A);

                  final IconData modeIcon = modeKey == 'normal_mode'
                      ? Icons.explore_rounded
                      : modeKey == 'timed_challenge'
                      ? Icons.timer_rounded
                      : Icons.bolt_rounded;

                  final String description = modeKey == 'normal_mode'
                      ? 'Play at your own pace'
                      : modeKey == 'timed_challenge'
                      ? 'Complete levels against the clock'
                      : 'Solve puzzles as quickly as possible';

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(22),
                        onTap: () async {
                          SettingsStorage.playSystemTapSound();
                          VibrationService.tap();

                          await SettingsStorage.setDefaultGameMode(
                            storageValue,
                          );

                          if (!mounted || !dialogContext.mounted) return;

                          setState(() => _defaultMode = storageValue);

                          Navigator.pop(dialogContext);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? modeColor.withValues(
                                    alpha: _isDark ? 0.15 : 0.075,
                                  )
                                : _dialogOptionColor,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: selected
                                  ? modeColor.withValues(alpha: 0.65)
                                  : _dividerColor,
                              width: selected ? 1.35 : 1,
                            ),
                            boxShadow: selected
                                ? [
                                    BoxShadow(
                                      color: modeColor.withValues(alpha: 0.08),
                                      blurRadius: 14,
                                      offset: const Offset(0, 4),
                                    ),
                                  ]
                                : [],
                          ),
                          child: Row(
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 240),
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  color: modeColor.withValues(
                                    alpha: selected ? 0.19 : 0.11,
                                  ),
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                child: Icon(
                                  modeIcon,
                                  color: modeColor,
                                  size: 23,
                                ),
                              ),
                              const SizedBox(width: 13),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      mode,
                                      style: TextStyle(
                                        color: selected ? modeColor : _ink,
                                        fontSize: _fs(14),
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      description,
                                      style: TextStyle(
                                        color: _muted,
                                        fontSize: _fs(11),
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                width: 23,
                                height: 23,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: selected
                                      ? modeColor
                                      : Colors.transparent,
                                  border: Border.all(
                                    color: selected
                                        ? modeColor
                                        : _muted.withValues(alpha: 0.35),
                                    width: selected ? 0 : 1.5,
                                  ),
                                ),
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 180),
                                  child: selected
                                      ? const Icon(
                                          Icons.check_rounded,
                                          key: ValueKey('selected'),
                                          color: Colors.white,
                                          size: 15,
                                        )
                                      : const SizedBox(
                                          key: ValueKey('unselected'),
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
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

  // RESET PROGRESS
  void _confirmReset() {
    if (_isResetting) return;

    bool isDialogOpen = true;

    Get.dialog<void>(
      PopScope(
        canPop: !_isResetting,
        child: StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(horizontal: 25),
              child: Container(
                padding: const EdgeInsets.fromLTRB(22, 23, 22, 20),
                decoration: BoxDecoration(
                  color: _surface,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: _cardBorder),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: _isDark ? 0.32 : 0.10,
                      ),
                      blurRadius: 35,
                      offset: const Offset(0, 16),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Warning icon
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _red.withValues(
                          alpha: _isDark ? 0.16 : 0.09,
                        ),
                        border: Border.all(
                          color: _red.withValues(alpha: 0.20),
                          width: 1,
                        ),
                      ),
                      child: const Icon(
                        Icons.restart_alt_rounded,
                        color: _red,
                        size: 33,
                      ),
                    ),

                    const SizedBox(height: 19),

                    // Title
                    Text(
                      'reset_progress_question'.tr,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _ink,
                        fontSize: _fs(19),
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                      ),
                    ),

                    const SizedBox(height: 9),

                    // Description
                    Text(
                      'reset_progress_message'.tr,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _muted,
                        fontSize: _fs(AppFontSize.md),
                        height: 1.55,
                        fontWeight: FontWeight.w500,
                      ),
                    ),

                     const SizedBox(height: 23),

                    // Action buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _isResetting
                                ? null
                                : () {
                              SettingsStorage.playSystemTapSound();
                              VibrationService.tap();

                              if (isDialogOpen) {
                                isDialogOpen = false;
                                Navigator.of(dialogContext).pop();
                              }
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _muted,
                              disabledForegroundColor:
                              _muted.withValues(alpha: 0.4),
                              side: BorderSide(
                                color: _dividerColor,
                              ),
                              padding: const EdgeInsets.symmetric(
                                vertical: 14,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                            ),
                            child: Text(
                              'cancel'.tr,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(width: 11),

                        Expanded(
                          child: ElevatedButton(
                            onPressed: _isResetting
                                ? null
                                : () async {
                              SettingsStorage.playSystemTapSound();
                              VibrationService.tap();

                              if (_isResetting) return;

                              setDialogState(() {
                                _isResetting = true;
                              });

                              try {
                                if (Get.isRegistered<GameController>()) {
                                  await Get.find<GameController>()
                                      .resetAllProgress();
                                } else {
                                  await Future.wait([
                                    GameStorage.clearProgress(
                                      GameMode.normal.name,
                                    ),
                                    GameStorage.clearProgress(
                                      GameMode.timedChallenge.name,
                                    ),
                                    GameStorage.clearProgress(
                                      GameMode.speedRun.name,
                                    ),
                                  ]);
                                }

                                if (!mounted ||
                                    !dialogContext.mounted) {
                                  return;
                                }

                                if (isDialogOpen) {
                                  isDialogOpen = false;
                                  Navigator.of(dialogContext).pop();
                                }

                                _showSnackbar(
                                  'progress_reset'.tr,
                                  'progress_reset_message'.tr,
                                );
                              } catch (e) {
                                if (!mounted ||
                                    !dialogContext.mounted) {
                                  return;
                                }

                                setDialogState(() {
                                  _isResetting = false;
                                });

                                _showSnackbar(
                                  'reset_failed'.tr,
                                  'reset_failed_message'.tr,
                                );
                              } finally {
                                _isResetting = false;
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _red,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor:
                              _red.withValues(alpha: 0.5),
                              disabledForegroundColor: Colors.white70,
                              elevation: 0,
                              shadowColor: _red.withValues(alpha: 0.25),
                              padding: const EdgeInsets.symmetric(
                                vertical: 14,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                            ),
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 180),
                              child: _isResetting
                                  ? const SizedBox(
                                key: ValueKey('loading'),
                                width: 19,
                                height: 19,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              )
                                  : Text(
                                'reset'.tr,
                                key: const ValueKey('reset'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
      barrierDismissible: !_isResetting,
    );
  }

  // SNACKBAR
  void _showSnackbar(String title, String message) {
    Get.snackbar(
      title,
      message,
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: _surface,
      colorText: _ink,
      borderRadius: 18,
      borderColor: _cardBorder,
      borderWidth: 1,
      margin: const EdgeInsets.all(16),
    );
  }
}

// MAZE BACKGROUND PAINTER
class _SettingsMazePainter extends CustomPainter {
  final Color color;

  const _SettingsMazePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    const double cell = 36;

    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;

    final rnd = math.Random(11);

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
  bool shouldRepaint(covariant _SettingsMazePainter old) {
    return old.color != color;
  }
}
