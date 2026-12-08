import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../controller/theme_controller.dart';
import '../../widgets/shimmer/banner_ad_shimmer.dart';
import 'ad_config.dart';

/// Anchored adaptive banner with silver shimmer loading.
class BannerAdService extends StatefulWidget {
  const BannerAdService({super.key});

  @override
  State<BannerAdService> createState() => _BannerAdServiceState();
}

class _BannerAdServiceState extends State<BannerAdService> {
  BannerAd? _ad;
  AdSize? _size;

  bool _loaded = false;
  bool _requested = false;

  bool get _isDark => Get.find<ThemeController>().isDarkMode.value;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  Future<void> _load() async {
    if (_requested) return;

    // Master + banner switches.
    if (!AdConfig.bannerEnabled) return;

    final id = AdConfig.bannerId;
    if (id.isEmpty) return;

    _requested = true;

    final width = MediaQuery.sizeOf(context).width.truncate();

    final size = await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(
      width,
    );

    if (!mounted) return;

    if (size == null) {
      setState(() {
        _requested = false;
      });
      return;
    }

    _size = size;

    final banner = BannerAd(
      adUnitId: id,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!mounted) return;

          setState(() {
            _ad = ad as BannerAd;
            _size = size;
            _loaded = true;
          });
        },
        onAdFailedToLoad: (ad, error) {
          debugPrint('Banner load failed: ${error.message}');
          ad.dispose();

          if (!mounted) return;

          setState(() {
            _ad = null;
            _size = null;
            _loaded = false;
            _requested = false;
          });
        },
      ),
    );

    _ad = banner;
    await banner.load();
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    final size = _size;

    if (!AdConfig.bannerEnabled) {
      return const SizedBox.shrink();
    }

    // Loaded banner.
    if (_loaded && ad != null && size != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: SizedBox(
          width: size.width.toDouble(),
          height: size.height.toDouble(),
          child: AdWidget(ad: ad),
        ),
      );
    }

    // No shimmer if loading has not started.
    if (!_requested) {
      return const SizedBox.shrink();
    }

    // Silver shimmer while banner loads.
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: BannerAdShimmer(
        isDark: _isDark,
        surface: _isDark ? const Color(0xFF12141F) : const Color(0xFFF4F5FA),
        height: size?.height.toDouble() ?? 60,
      ),
    );
  }
}
