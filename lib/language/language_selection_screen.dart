import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../constants/app_font_size.dart';
import '../constants/app_languages.dart';
import '../controller/app_language_controller.dart';
import '../controller/theme_controller.dart';
import '../screen/onboarding/onboarding_screen.dart';
import '../services/ads/ad_config.dart';
import '../services/ads/native_ad_service.dart';
import '../services/remote_config_service.dart';
import '../services/vibration_service.dart';
import '../storage/settings_storage.dart';

/// Shown only once on first launch (after splash, before onboarding).
/// For changing language later, see LanguageScreen (Settings).
class LanguageSelectionScreen extends StatefulWidget {
  const LanguageSelectionScreen({super.key});

  @override
  State<LanguageSelectionScreen> createState() =>
      _LanguageSelectionScreenState();
}

class _LanguageSelectionScreenState extends State<LanguageSelectionScreen> {
  static const Color _accent = Color(0xFF8175FF);
  static const Color _accentDeep = Color(0xFF4B3FD1);

  static const Color _darkBg = Color(0xFF07080F);
  static const Color _darkSurface = Color(0xFF12141F);
  static const Color _darkText = Color(0xFFF7F7FC);
  static const Color _darkMuted = Color(0xFF8E92AB);

  static const Color _lightBg = Color(0xFFF4F5FA);
  static const Color _lightSurface = Color(0xFFFFFFFF);
  static const Color _lightText = Color(0xFF14162A);
  static const Color _lightMuted = Color(0xFF6F7390);

  late final ThemeController _themeController;
  late final AppLanguageController _languageController;

  bool _isNavigating = false;

  @override
  void initState() {
    super.initState();
    _themeController = Get.find<ThemeController>();
    _languageController = Get.find<AppLanguageController>();
  }

  double _fs(double size) => AppFontSize.s(context, size);

  Future<void> _continue() async {
    if (_isNavigating) return;
    setState(() => _isNavigating = true);

    SettingsStorage.playSystemTapSound();
    VibrationService.tap();

    try {
      await SettingsStorage.setLanguageSelected(true);
    } catch (e) {
      debugPrint('Language storage error: $e');
    }

    if (!mounted) return;

    Get.off(
      () => const OnboardingScreen(),
      transition: Transition.fadeIn,
      duration: const Duration(milliseconds: 500),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isDark = _themeController.isDarkMode.value;
      final selectedCode = _languageController.locale.value.languageCode;

      final bg = isDark ? _darkBg : _lightBg;
      final surface = isDark ? _darkSurface : _lightSurface;
      final ink = isDark ? _darkText : _lightText;
      final muted = isDark ? _darkMuted : _lightMuted;
      final border = isDark
          ? Colors.white.withValues(alpha: 0.08)
          : Colors.black.withValues(alpha: 0.055);

      // Master switch + native switch from Remote Config.
      // Master switch + native switch + this screen's switch.
      final showAd = AdConfig.nativeEnabled &&
          RemoteConfigService.instance.nativeLanguageSelectionEnabled;

      // Back button / swipe back is blocked so this step can't be skipped.
      return PopScope(
        canPop: false,
        child: Scaffold(
          backgroundColor: bg,
          body: Stack(
            children: [
              Positioned(
                top: -150,
                right: -120,
                child: _glow(360, _accent, isDark ? 0.24 : 0.13),
              ),
              Positioned(
                bottom: -150,
                left: -150,
                child: _glow(340, _accentDeep, isDark ? 0.16 : 0.08),
              ),
              SafeArea(
                child: Column(
                  children: [
                    _buildHeader(ink, muted),
                    Expanded(
                      child: ListView.separated(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
                        itemCount: AppLanguages.languages.length + (showAd ? 1 : 0),
                        separatorBuilder: (_, _) => const SizedBox(height: 14),
                        itemBuilder: (context, index) {
                          // Native ad card goes after the last language.
                          if (showAd && index == AppLanguages.languages.length) {
                            return NativeAdService(
                              key: const ValueKey(
                                'language_selection_native_ad',
                              ),
                              placement: 'language_selection',
                              accent: _accent,
                              isDark: isDark,
                              surface: surface,
                              textPrimary: ink,
                              textSecondary: muted,
                            );
                          }

                          final lang = AppLanguages.languages[index];
                          final code = lang['code']!;
                          final selected = selectedCode == code;

                          return TweenAnimationBuilder<double>(
                            tween: Tween<double>(begin: 0, end: 1),
                            duration: Duration(milliseconds: 380 + index * 90),
                            curve: Curves.easeOutCubic,
                            builder: (context, t, child) {
                              return Opacity(
                                opacity: t,
                                child: Transform.translate(
                                  offset: Offset(0, (1 - t) * 18),
                                  child: child,
                                ),
                              );
                            },
                            child: _buildLanguageCard(
                              lang: lang,
                              selected: selected,
                              isDark: isDark,
                              surface: surface,
                              border: border,
                              ink: ink,
                              muted: muted,
                            ),
                          );
                        },
                      ),
                    ),
                    _buildContinueButton(),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  // ---------------------------------------------------------------------------
  // Header
  // ---------------------------------------------------------------------------

  Widget _buildHeader(Color ink, Color muted) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 22, 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Icon container
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_accent, _accentDeep],
              ),
              boxShadow: [
                BoxShadow(
                  color: _accent.withValues(alpha: 0.24),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: const Icon(
              Icons.translate_rounded,
              color: Colors.white,
              size: 27,
            ),
          ),

          const SizedBox(width: 16),

          // Title and subtitle
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'select_language'.tr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: ink,
                    fontSize: _fs(27),
                    height: 1.15,
                    letterSpacing: -0.8,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  'language_subtitle'.tr,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: muted,
                    fontSize: _fs(AppFontSize.lg),
                    height: 1.35,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Language card
  // ---------------------------------------------------------------------------

  Widget _buildLanguageCard({
    required Map<String, String> lang,
    required bool selected,
    required bool isDark,
    required Color surface,
    required Color border,
    required Color ink,
    required Color muted,
  }) {
    final code = lang['code']!;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: selected
            ? _accent.withValues(alpha: isDark ? 0.16 : 0.08)
            : surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: selected ? _accent : border,
          width: selected ? 1.5 : 1,
        ),
        boxShadow: [
          if (selected)
            BoxShadow(
              color: _accent.withValues(alpha: isDark ? 0.22 : 0.16),
              blurRadius: 22,
              offset: const Offset(0, 8),
            )
          else if (!isDark)
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          splashColor: _accent.withValues(alpha: 0.12),
          highlightColor: _accent.withValues(alpha: 0.06),
          onTap: () async {
            if (selected || _isNavigating) return;

            SettingsStorage.playSystemTapSound();
            VibrationService.tap();

            await _languageController.changeLanguage(code);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 240),
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: selected
                        ? const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [_accent, _accentDeep],
                          )
                        : null,
                    color: selected
                        ? null
                        : _accent.withValues(alpha: isDark ? 0.14 : 0.1),
                  ),
                  child: Text(
                    code.toUpperCase(),
                    style: TextStyle(
                      color: selected ? Colors.white : _accent,
                      fontSize: _fs(AppFontSize.md),
                      letterSpacing: 0.4,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        lang['native']!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: selected ? _accent : ink,
                          fontSize: _fs(AppFontSize.xl),
                          letterSpacing: -0.2,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        lang['english']!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: muted,
                          fontSize: _fs(AppFontSize.xs + 0.5),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder: (child, animation) {
                    return ScaleTransition(
                      scale: animation,
                      child: FadeTransition(opacity: animation, child: child),
                    );
                  },
                  child: Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    key: ValueKey<bool>(selected),
                    size: 26,
                    color: selected ? _accent : muted.withValues(alpha: 0.5),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Continue button
  // ---------------------------------------------------------------------------

  Widget _buildContinueButton() {
    return Padding(
      // Top gap keeps the button away from the ad (avoids accidental clicks).
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: SizedBox(
        width: double.infinity,
        height: 59,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: _accent.withValues(alpha: 0.22),
                blurRadius: 20,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: ElevatedButton(
            onPressed: _isNavigating ? null : _continue,
            style: ElevatedButton.styleFrom(
              backgroundColor: _accent,
              disabledBackgroundColor: _accent.withValues(alpha: 0.65),
              foregroundColor: const Color(0xFF080911),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            child: _isNavigating
                ? const SizedBox(
                    width: 23,
                    height: 23,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Color(0xFF080911),
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'onb_continue'.tr,
                        style: TextStyle(
                          fontSize: _fs(AppFontSize.lg),
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.4,
                        ),
                      ),
                      const SizedBox(width: 11),
                      const Icon(Icons.arrow_forward_rounded, size: 21),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _glow(double size, Color color, double alpha) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color.withValues(alpha: alpha),
              color.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );
  }
}
