import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../constants/app_font_size.dart';
import '../../controller/app_language_controller.dart';
import '../../controller/game_controller.dart';
import '../../controller/theme_controller.dart';
import '../../modes/game_mode.dart';
import '../../services/ads/banner_ad_service.dart';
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

  List<BoxShadow> get _cardShadow => [
    BoxShadow(
      color: _isDark
          ? Colors.black.withValues(alpha: 0.25)
          : const Color(0xFF8175FF).withValues(alpha: 0.055),
      blurRadius: 24,
      offset: const Offset(0, 9),
    ),
  ];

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

                          const SizedBox(height: 13),
                          _buildSettingsCard([
                            _buildSwitchTile(
                              icon: Icons.volume_up_rounded,
                              iconColor: _accent,
                              title: 'sound_effects'.tr,
                              subtitle: 'sound_effects_subtitle'.tr,
                              value: _soundEnabled,
                              onChanged: (value) async {
                                setState(() => _soundEnabled = value);
                                await SettingsStorage.setSoundEnabled(value);
                              },
                            ),
                            _buildDivider(),
                            _buildSwitchTile(
                              icon: Icons.touch_app_rounded,
                              iconColor: const Color(0xFFFFB34F),
                              title: 'system_tap_sound'.tr,
                              subtitle: 'system_tap_subtitle'.tr,
                              value: _systemTapSoundEnabled,
                              onChanged: (value) async {
                                setState(() {
                                  _systemTapSoundEnabled = value;
                                });
                                await SettingsStorage.setSystemTapSoundEnabled(
                                  value,
                                );
                              },
                            ),
                            _buildDivider(),
                            _buildSwitchTile(
                              icon: Icons.vibration_rounded,
                              iconColor: const Color(0xFF35D68A),
                              title: 'vibration'.tr,
                              subtitle: 'vibration_subtitle'.tr,
                              value: _vibrationEnabled,
                              onChanged: (value) async {
                                setState(() => _vibrationEnabled = value);
                                await SettingsStorage.setVibrationEnabled(
                                  value,
                                );
                              },
                            ),
                            _buildDivider(),
                            _buildActionTile(
                              icon: Icons.timer_rounded,
                              iconColor: const Color(0xFFFFB34F),
                              title: 'default_game_mode'.tr,
                              subtitle: _modeLabel(_defaultMode),
                              onTap: _showGameModeDialog,
                            ),
                          ]),
                          const SizedBox(height: 22),

                          // CUSTOMIZATION
                          // _sectionTitle(
                          //   'Customization',
                          //   Icons.palette_rounded,
                          // ),
                          // const SizedBox(height: 13),
                          //
                          // _buildCustomizationCard(),
                          const SizedBox(height: 20),

                          // PREFERENCES
                          _sectionTitle('preferences'.tr, Icons.tune_rounded),

                          const SizedBox(height: 13),
                          _buildSettingsCard([
                            _buildSwitchTile(
                              icon: Icons.dark_mode_rounded,
                              iconColor: const Color(0xFF6D9FFF),
                              title: 'dark_mode'.tr,
                              subtitle: 'dark_mode_subtitle'.tr,
                              value: _darkModeEnabled,
                              onChanged: (value) async {
                                setState(() => _darkModeEnabled = value);
                                await _themeController.toggleTheme(value);
                              },
                            ),
                            _buildDivider(),
                            _buildActionTile(
                              icon: Icons.language_rounded,
                              iconColor: const Color(0xFF35D68A),
                              title: 'language'.tr,
                              subtitle: Get.find<AppLanguageController>()
                                  .selectedLanguageName,
                              onTap: () => Get.to(
                                () => const LanguageScreen(),
                                transition: Transition.rightToLeft,
                                duration: const Duration(milliseconds: 350),
                              ),
                            ),
                            _buildDivider(),
                            _buildActionTile(
                              icon: Icons.restart_alt_rounded,
                              iconColor: _red,
                              title: 'reset_progress'.tr,
                              subtitle: 'reset_progress_subtitle'.tr,
                              onTap: _confirmReset,
                              danger: true,
                            ),
                          ]),
                          const SizedBox(height: 20),

                          // ABOUT
                          _sectionTitle('about'.tr, Icons.info_outline_rounded),

                          const SizedBox(height: 13),
                          _buildSettingsCard([
                            _buildActionTile(
                              icon: Icons.shield_outlined,
                              iconColor: _accent,
                              title: 'privacy_policy'.tr,
                              subtitle: 'privacy_subtitle'.tr,
                              onTap: _openPrivacyPolicy,
                            ),
                            _buildDivider(),
                            _buildActionTile(
                              icon: Icons.info_outline_rounded,
                              iconColor: const Color(0xFF6D9FFF),
                              title: 'app_version'.tr,
                              subtitle: _appVersion,
                              showArrow: false,
                              onTap: () {},
                            ),
                          ]),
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
  // SETTINGS CARD
  // --------------------------------------------------

  Widget _buildSettingsCard(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: _cardBorder),
        boxShadow: _cardShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(25),
        child: Column(children: children),
      ),
    );
  }

  Widget _buildDivider() {
    return Padding(
      padding: const EdgeInsets.only(left: 76, right: 18),
      child: Divider(height: 1, thickness: 1, color: _dividerColor),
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
                          'Personalize your game',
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
                      'Arrow & Board themes to match your style.',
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
                          'Customize',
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

  // --------------------------------------------------
  // SWITCH TILE
  // --------------------------------------------------

  Widget _buildSwitchTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      child: Row(
        children: [
          _buildIconBox(icon, iconColor),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: _ink,
                    fontSize: _fs(AppFontSize.lg),
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: _muted,
                    fontSize: _fs(AppFontSize.xs + 0.5),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          AppSwitch(
            value: value,
            onChanged: (newValue) async {
              await SettingsStorage.playSystemTapSound();
              VibrationService.tap();
              onChanged(newValue);
            },
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // ACTION TILE
  // --------------------------------------------------

  Widget _buildActionTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool showArrow = true,
    bool danger = false,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () async {
          await SettingsStorage.playSystemTapSound();
          VibrationService.tap();
          onTap();
        },
        splashColor: iconColor.withValues(alpha: 0.08),
        highlightColor: iconColor.withValues(alpha: 0.04),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
          child: Row(
            children: [
              _buildIconBox(icon, iconColor),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: danger ? _red : _ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: _muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (showArrow)
                Container(
                  width: 29,
                  height: 29,
                  decoration: BoxDecoration(
                    color: _isDark
                        ? Colors.white.withValues(alpha: 0.055)
                        : const Color(0xFFF2F3F9),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    color: _muted,
                    size: 19,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // ICON BOX
  // --------------------------------------------------

  Widget _buildIconBox(IconData icon, Color color) {
    return Container(
      width: 45,
      height: 45,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: _isDark ? 0.23 : 0.13),
            color.withValues(alpha: _isDark ? 0.10 : 0.055),
          ],
        ),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: color.withValues(alpha: 0.16)),
      ),
      child: Icon(icon, color: color, size: 21),
    );
  }

  // --------------------------------------------------
  // DEFAULT GAME MODE DIALOG
  // --------------------------------------------------
  void _showGameModeDialog() {
    final modes = ['normal_mode', 'timed_challenge', 'speed_run'];

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: _surface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(27),
            side: BorderSide(color: _cardBorder),
          ),
          title: Text(
            'default_game_mode'.tr,
            style: TextStyle(
              color: _ink,
              fontWeight: FontWeight.w900,
              fontSize: _fs(19),
              letterSpacing: -0.4,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: modes.map((modeKey) {
              final mode = modeKey.tr;

              final selected =
                  _defaultMode == mode ||
                  (_defaultMode == 'Normal Mode' && modeKey == 'normal_mode');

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

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(17),
                  onTap: () async {
                    SettingsStorage.playSystemTapSound();
                    VibrationService.tap();

                    // Save the original English value because
                    // SettingsStorage uses these values.
                    final storageValue = modeKey == 'normal_mode'
                        ? 'Normal Mode'
                        : modeKey == 'timed_challenge'
                        ? 'Timed Challenge'
                        : 'Speed Run';

                    await SettingsStorage.setDefaultGameMode(storageValue);

                    if (!mounted || !dialogContext.mounted) return;

                    setState(() => _defaultMode = storageValue);

                    Navigator.pop(dialogContext);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? modeColor.withValues(alpha: _isDark ? 0.16 : 0.09)
                          : _dialogOptionColor,
                      borderRadius: BorderRadius.circular(17),
                      border: Border.all(
                        color: selected
                            ? modeColor.withValues(alpha: 0.55)
                            : _dividerColor,
                        width: selected ? 1.3 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 37,
                          height: 37,
                          decoration: BoxDecoration(
                            color: modeColor.withValues(alpha: 0.13),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(modeIcon, color: modeColor, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            mode,
                            style: TextStyle(
                              color: selected ? modeColor : _ink,
                              fontSize: _fs(AppFontSize.md),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Icon(
                          selected
                              ? Icons.check_circle_rounded
                              : Icons.circle_outlined,
                          color: selected
                              ? modeColor
                              : _muted.withValues(alpha: 0.4),
                          size: selected ? 21 : 20,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }

  // --------------------------------------------------
  // RESET PROGRESS
  // --------------------------------------------------

  void _confirmReset() {
    if (_isResetting) return;

    bool isDialogOpen = true;

    Get.dialog<void>(
      PopScope(
        canPop: !_isResetting,
        child: StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              backgroundColor: _surface,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(27),
                side: BorderSide(color: _cardBorder),
              ),
              icon: Container(
                width: 57,
                height: 57,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _red.withValues(alpha: _isDark ? 0.18 : 0.10),
                ),
                child: const Icon(
                  Icons.restart_alt_rounded,
                  color: _red,
                  size: 29,
                ),
              ),
              title: Text(
                'reset_progress_question'.tr,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.4,
                ),
              ),
              content: Text(
                'reset_progress_message'.tr,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _muted,
                  height: 1.5,
                  fontSize: _fs(AppFontSize.md),
                ),
              ),
              actionsAlignment: MainAxisAlignment.center,
              actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              actions: [
                TextButton(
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
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'cancel'.tr,
                    style: TextStyle(
                      color: _isResetting
                          ? _muted.withValues(alpha: 0.4)
                          : _muted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: _isResetting
                      ? null
                      : () async {
                          SettingsStorage.playSystemTapSound();
                          VibrationService.tap();

                          // Prevent multiple reset requests.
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
                                GameStorage.clearProgress(GameMode.normal.name),
                                GameStorage.clearProgress(
                                  GameMode.timedChallenge.name,
                                ),
                                GameStorage.clearProgress(
                                  GameMode.speedRun.name,
                                ),
                              ]);
                            }

                            if (!mounted || !dialogContext.mounted) return;

                            // Close the dialog exactly once.
                            if (isDialogOpen) {
                              isDialogOpen = false;
                              Navigator.of(dialogContext).pop();
                            }

                            _showSnackbar(
                              'progress_reset'.tr,
                              'progress_reset_message'.tr,
                            );
                          } catch (e) {
                            if (!mounted || !dialogContext.mounted) return;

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
                    disabledBackgroundColor: _red.withValues(alpha: 0.5),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 26,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _isResetting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          'reset'.tr,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                ),
              ],
            );
          },
        ),
      ),
      barrierDismissible: !_isResetting,
    );
  }

  // --------------------------------------------------
  // SNACKBAR
  // --------------------------------------------------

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

// --------------------------------------------------
// MAZE BACKGROUND PAINTER
// --------------------------------------------------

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
