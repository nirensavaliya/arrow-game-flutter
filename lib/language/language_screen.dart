import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../constants/app_font_size.dart';
import '../controller/app_language_controller.dart';
import '../controller/theme_controller.dart';
import '../services/ads/ad_config.dart';
import '../services/ads/native_ad_service.dart';
import '../services/vibration_service.dart';
import '../storage/settings_storage.dart';
import '../widgets/round_button.dart';

class LanguageScreen extends StatelessWidget {
  const LanguageScreen({super.key});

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

  static const List<Map<String, String>> _languages = [
    {'code': 'en', 'native': 'English', 'english': 'English'},
    {'code': 'gu', 'native': 'ગુજરાતી', 'english': 'Gujarati'},
    {'code': 'hi', 'native': 'हिन्दी', 'english': 'Hindi'},
  ];

  @override
  Widget build(BuildContext context) {
    final themeController = Get.find<ThemeController>();
    final languageController = Get.find<AppLanguageController>();

    double fs(double size) => AppFontSize.s(context, size);

    return Obx(() {
      final isDark = themeController.isDarkMode.value;
      final selectedCode = languageController.locale.value.languageCode;

      final bg = isDark ? _darkBg : _lightBg;
      final surface = isDark ? _darkSurface : _lightSurface;
      final ink = isDark ? _darkText : _lightText;
      final muted = isDark ? _darkMuted : _lightMuted;
      final border = isDark
          ? Colors.white.withValues(alpha: 0.08)
          : Colors.black.withValues(alpha: 0.055);

      // Master switch + native switch from Remote Config.
      final showAd = AdConfig.nativeEnabled;

      return Scaffold(
        backgroundColor: bg,
        body: Stack(
          children: [
            // Background glows (same as settings screen)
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
                  // App bar
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
                    child: Row(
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
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'select_language'.tr,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: ink,
                                  fontSize: fs(23),
                                  letterSpacing: -0.7,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'language_subtitle'.tr,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: muted,
                                  fontSize: fs(AppFontSize.xs + 0.5),
                                  height: 1.3,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Language list
                  Expanded(
                    child: ListView.separated(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(18, 28, 18, 30),
                      itemCount: _languages.length + (showAd ? 1 : 0),
                      separatorBuilder: (_, _) => const SizedBox(height: 14),
                      itemBuilder: (context, index) {
                        // Big native ad card goes after the last language.
                        if (showAd && index == _languages.length) {
                          return NativeAdService(
                            placement: 'language',
                            accent: _accent,
                            isDark: isDark,
                            surface: surface,
                            textPrimary: ink,
                            textSecondary: muted,key: const ValueKey('language_native_ad'),

                          );
                        }

                        final lang = _languages[index];
                        final code = lang['code']!;
                        final selected = selectedCode == code;

                        // Soft staggered entrance.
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
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOutCubic,
                            decoration: BoxDecoration(
                              color: selected
                                  ? _accent.withValues(
                                      alpha: isDark ? 0.16 : 0.08,
                                    )
                                  : surface,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: selected ? _accent : border,
                                width: selected ? 1.5 : 1,
                              ),
                              boxShadow: [
                                if (selected)
                                  BoxShadow(
                                    color: _accent.withValues(
                                      alpha: isDark ? 0.22 : 0.16,
                                    ),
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
                                  if (selected) return;

                                  SettingsStorage.playSystemTapSound();
                                  VibrationService.tap();

                                  await languageController.changeLanguage(code);
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  child: Row(
                                    children: [
                                      // Language code badge.
                                      AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 240,
                                        ),
                                        width: 46,
                                        height: 46,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            18,
                                          ),
                                          gradient: selected
                                              ? const LinearGradient(
                                                  begin: Alignment.topLeft,
                                                  end: Alignment.bottomRight,
                                                  colors: [
                                                    _accent,
                                                    _accentDeep,
                                                  ],
                                                )
                                              : null,
                                          color: selected
                                              ? null
                                              : _accent.withValues(
                                                  alpha: isDark ? 0.14 : 0.1,
                                                ),
                                        ),
                                        child: Text(
                                          code.toUpperCase(),
                                          style: TextStyle(
                                            color: selected
                                                ? Colors.white
                                                : _accent,
                                            fontSize: fs(AppFontSize.md),
                                            letterSpacing: 0.4,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              lang['native']!,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: selected ? _accent : ink,
                                                fontSize: fs(AppFontSize.xl),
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
                                                fontSize: fs(
                                                  AppFontSize.xs + 0.5,
                                                ),
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      // Selection indicator.
                                      AnimatedSwitcher(
                                        duration: const Duration(
                                          milliseconds: 220,
                                        ),
                                        transitionBuilder: (child, animation) {
                                          return ScaleTransition(
                                            scale: animation,
                                            child: FadeTransition(
                                              opacity: animation,
                                              child: child,
                                            ),
                                          );
                                        },
                                        child: Icon(
                                          selected
                                              ? Icons.check_circle_rounded
                                              : Icons.circle_outlined,
                                          key: ValueKey<bool>(selected),
                                          size: 26,
                                          color: selected
                                              ? _accent
                                              : muted.withValues(alpha: 0.5),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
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
