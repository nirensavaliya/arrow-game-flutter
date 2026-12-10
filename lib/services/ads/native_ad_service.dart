
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../widgets/shimmer/native_ad_shimmer.dart';
import 'ad_config.dart';

/// Self-loading native ad card.
///
/// Loading  -> Shows shimmer.
/// Loaded   -> Shows native ad.
/// Failed   -> Collapses completely.
/// Disabled -> Collapses completely.
class NativeAdService extends StatefulWidget {
  final Color accent;
  final bool isDark;
  final Color surface;
  final Color textPrimary;
  final Color textSecondary;

  const NativeAdService({
    super.key,
    required this.accent,
    required this.isDark,
    required this.surface,
    required this.textPrimary,
    required this.textSecondary,
  });

  @override
  State<NativeAdService> createState() => _NativeAdServiceState();
}

class _NativeAdServiceState extends State<NativeAdService> {
  NativeAd? _ad;

  bool _loaded = false;
  bool _failed = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (!_started) {
      _started = true;
      _load();
    }
  }

  void _load() {
    final id = AdConfig.nativeId;

    if (!AdConfig.nativeEnabled || id.isEmpty) {
      debugPrint(
        'NativeAd skipped: enabled=${AdConfig.nativeEnabled}, '
            'idEmpty=${id.isEmpty}',
      );

      _failed = true;
      return;
    }

    debugPrint('NativeAd: Requesting ad...');

    final nativeAd = NativeAd(
      adUnitId: id,
      request: const AdRequest(),
      listener: NativeAdListener(
        onAdLoaded: (ad) {
          debugPrint('NativeAd: Successfully loaded.');

          if (!mounted || _ad != ad) {
            ad.dispose();
            return;
          }

          setState(() {
            _loaded = true;
            _failed = false;
          });
        },

        onAdFailedToLoad: (ad, error) {
          debugPrint(
            'NativeAd failed:\n'
                'Code: ${error.code}\n'
                'Domain: ${error.domain}\n'
                'Message: ${error.message}',
          );

          ad.dispose();

          if (!mounted || _ad != ad) return;

          setState(() {
            _ad = null;
            _loaded = false;
            _failed = true;
          });
        },

        onAdImpression: (ad) {
          debugPrint('NativeAd: Impression recorded.');
        },

        onAdClicked: (ad) {
          debugPrint('NativeAd: Clicked.');
        },
      ),

      nativeTemplateStyle: NativeTemplateStyle(
        templateType: TemplateType.medium,
        mainBackgroundColor: widget.surface,
        cornerRadius: 20,

        callToActionTextStyle: NativeTemplateTextStyle(
          textColor: Colors.white,
          backgroundColor: widget.accent,
          style: NativeTemplateFontStyle.bold,
          size: 14,
        ),

        primaryTextStyle: NativeTemplateTextStyle(
          textColor: widget.textPrimary,
          style: NativeTemplateFontStyle.bold,
          size: 15,
        ),

        secondaryTextStyle: NativeTemplateTextStyle(
          textColor: widget.textSecondary,
          size: 12,
        ),

        tertiaryTextStyle: NativeTemplateTextStyle(
          textColor: widget.textSecondary,
          size: 12,
        ),
      ),
    );

    _ad = nativeAd;
    nativeAd.load();
  }

  @override
  void dispose() {
    _ad?.dispose();
    _ad = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Ads disabled or loading failed: remove the entire space.
    if (_failed) {
      return const SizedBox.shrink();
    }

    // Loading: display shimmer instead of blank space.
    if (!_loaded || _ad == null) {
      return NativeAdShimmer(
        accent: widget.accent,
        isDark: widget.isDark,
        surface: widget.surface,
        height: 336,
      );
    }

    // Loaded: display the actual native ad.
    const radius = 28.0;

    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: 320,
        maxHeight: 352,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Container(
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: widget.accent.withValues(alpha: 0.20),
              width: 1,
            ),
          ),
          child: AdWidget(ad: _ad!),
        ),
      ),
    );
  }
}