import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../constants/app_font_size.dart';
import '../constants/app_languages.dart';
import '../controller/app_language_controller.dart';
import '../controller/theme_controller.dart';
import '../services/ads/ad_config.dart';
import '../services/ads/native_ad_service.dart';
import '../services/remote_config_service.dart';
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

      final showAd =
          AdConfig.nativeEnabled &&
          RemoteConfigService.instance.nativeLanguageEnabled;

      return Scaffold(
        backgroundColor: bg,
        body: Stack(
          children: [
            // Background decoration.
            Positioned(
              top: -150,
              right: -130,
              child: _glow(370, _accent, isDark ? 0.22 : 0.10),
            ),
            Positioned(
              bottom: -150,
              left: -150,
              child: _glow(350, _accentDeep, isDark ? 0.15 : 0.07),
            ),

            SafeArea(
              child: Column(
                children: [
                  // Header.
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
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
                              const SizedBox(height: 3),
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
                  // Language list.
                  Expanded(
                    child: ListView.separated(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
                      itemCount:
                          AppLanguages.languages.length + (showAd ? 1 : 0),
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        // Native ad after the last language.
                        if (showAd && index == AppLanguages.languages.length) {
                          return NativeAdService(
                            key: const ValueKey('language_native_ad'),
                            placement: 'language',
                            accent: _accent,
                            isDark: isDark,
                            surface: surface,
                            textPrimary: ink,
                            textSecondary: muted,
                          );
                        }

                        final lang = AppLanguages.languages[index];

                        final code = lang['code'] ?? 'en';
                        final nativeName =
                            lang['native'] ?? lang['english'] ?? 'English';
                        final englishName = lang['english'] ?? nativeName;

                        final selected = selectedCode == code;

                        return TweenAnimationBuilder<double>(
                          key: ValueKey(code),
                          tween: Tween<double>(begin: 0, end: 1),
                          duration: Duration(milliseconds: 280 + index * 55),
                          curve: Curves.easeOutCubic,
                          builder: (context, value, child) {
                            return Opacity(
                              opacity: value,
                              child: Transform.translate(
                                offset: Offset(0, (1 - value) * 10),
                                child: child,
                              ),
                            );
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            decoration: BoxDecoration(
                              color: selected
                                  ? _accent.withValues(
                                      alpha: isDark ? 0.12 : 0.055,
                                    )
                                  : surface,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: selected
                                    ? _accent.withValues(alpha: 0.75)
                                    : border,
                                width: selected ? 1.3 : 1,
                              ),
                              boxShadow: [
                                if (selected)
                                  BoxShadow(
                                    color: _accent.withValues(
                                      alpha: isDark ? 0.12 : 0.08,
                                    ),
                                    blurRadius: 14,
                                    offset: const Offset(0, 4),
                                  )
                                else if (!isDark)
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                      alpha: 0.025,
                                    ),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                              ],
                            ),
                            child: Material(
                              color: Colors.transparent,
                              borderRadius: BorderRadius.circular(18),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(18),
                                splashColor: _accent.withValues(alpha: 0.10),
                                highlightColor: _accent.withValues(alpha: 0.04),
                                onTap: () async {
                                  if (selected) return;

                                  SettingsStorage.playSystemTapSound();
                                  VibrationService.tap();

                                  await languageController.changeLanguage(code);
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 9,
                                  ),
                                  child: Row(
                                    children: [
                                      // Compact country flag.
                                      Container(
                                        width: 42,
                                        height: 42,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: _accent.withValues(
                                            alpha: selected ? 0.14 : 0.075,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            13,
                                          ),
                                          border: Border.all(
                                            color: _accent.withValues(
                                              alpha: selected ? 0.22 : 0.07,
                                            ),
                                          ),
                                        ),
                                        child: Text(
                                          lang['flag'] ?? '🌐',
                                          style: const TextStyle(fontSize: 22),
                                        ),
                                      ),

                                      const SizedBox(width: 12),

                                      // Language information.
                                      Expanded(
                                        child: code == 'es'
                                            ? Row(
                                          children: [
                                            // Left: Spanish language names.
                                            Expanded(
                                              flex: 2,
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    nativeName,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color: selected ? _accent : ink,
                                                      fontSize: fs(15.5),
                                                      letterSpacing: -0.25,
                                                      fontWeight: FontWeight.w800,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    englishName,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color: muted,
                                                      fontSize: fs(10.5),
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            // Right: Four countries in 2 × 2 layout.
                                            Expanded(
                                              flex: 5,
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: _buildCountryLabel(
                                                          '🇦🇷', 'Argentina', muted, fs,
                                                        ),
                                                      ),
                                                      Expanded(
                                                        child: _buildCountryLabel(
                                                          '🇨🇴', 'Colombia', muted, fs,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: _buildCountryLabel(
                                                          '🇲🇽', 'Mexico', muted, fs,
                                                        ),
                                                      ),
                                                      Expanded(
                                                        child: _buildCountryLabel(
                                                          '🇵🇪', 'Peru', muted, fs,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        )
                                            : Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              nativeName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: selected ? _accent : ink,
                                                fontSize: fs(15.5),
                                                letterSpacing: -0.25,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Row(
                                              children: [
                                                Flexible(
                                                  child: Text(
                                                    englishName,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color: muted,
                                                      fontSize: fs(10.5),
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                                Padding(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6),
                                                  child: Container(
                                                    width: 3,
                                                    height: 3,
                                                    decoration: BoxDecoration(
                                                      color: muted.withValues(alpha: 0.55),
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                                ),
                                                Flexible(
                                                  child: Text(
                                                    lang['country'] ?? '',
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color: muted,
                                                      fontSize: fs(10.5),
                                                      fontWeight: FontWeight.w500,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),

                                      const SizedBox(width: 10),

                                      // Premium selection indicator.
                                      AnimatedSwitcher(
                                        duration: const Duration(
                                          milliseconds: 200,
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
                                        child: selected
                                            ? Container(
                                                key: const ValueKey('selected'),
                                                width: 25,
                                                height: 25,
                                                decoration: const BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  gradient: LinearGradient(
                                                    begin: Alignment.topLeft,
                                                    end: Alignment.bottomRight,
                                                    colors: [
                                                      _accent,
                                                      _accentDeep,
                                                    ],
                                                  ),
                                                ),
                                                child: const Icon(
                                                  Icons.check_rounded,
                                                  color: Colors.white,
                                                  size: 16,
                                                ),
                                              )
                                            : Icon(
                                                Icons.circle_outlined,
                                                key: const ValueKey(
                                                  'unselected',
                                                ),
                                                size: 23,
                                                color: muted.withValues(
                                                  alpha: 0.35,
                                                ),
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

  Widget _buildCountryLabel(
    String flag,
    String country,
    Color muted,
    double Function(double) fs,
  ) {
    return Row(
      children: [
        Text(flag, style: const TextStyle(fontSize: 12)),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            country,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: muted,
              fontSize: fs(10),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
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
