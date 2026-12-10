//
// import 'package:flutter/material.dart';
// import 'package:get/get.dart';
// import 'package:google_mobile_ads/google_mobile_ads.dart';
//
// import '../../controller/theme_controller.dart';
// import '../../widgets/shimmer/banner_ad_shimmer.dart';
// import 'ad_config.dart';
//
// class BannerAdService extends StatefulWidget {
//   const BannerAdService({super.key});
//
//   @override
//   State<BannerAdService> createState() => _BannerAdServiceState();
// }
//
// class _BannerAdServiceState extends State<BannerAdService> {
//   BannerAd? _ad;
//   AdSize? _size;
//
//   bool _loaded = false;
//   bool _loading = false;
//   bool _requested = false;
//   bool _failed = false;
//
//   bool get _isDark =>
//       Get.find<ThemeController>().isDarkMode.value;
//
//   @override
//   void didChangeDependencies() {
//     super.didChangeDependencies();
//
//     if (!_requested) {
//       _loadBannerAd();
//     }
//   }
//
//   Future<void> _loadBannerAd() async {
//     if (_requested || _loading) return;
//
//     if (!AdConfig.bannerEnabled) return;
//
//     final String adUnitId = AdConfig.bannerId;
//
//     if (adUnitId.isEmpty) {
//       debugPrint('BANNER: Ad Unit ID is empty');
//       return;
//     }
//
//     _requested = true;
//     _loading = true;
//
//     if (mounted) {
//       setState(() {
//         _failed = false;
//         _loaded = false;
//       });
//     }
//
//     debugPrint('BANNER: Request started');
//
//     try {
//       final int width = MediaQuery.sizeOf(context).width.truncate();
//
//       final AdSize? adaptiveSize =
//       await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(
//         width,
//       );
//
//       if (!mounted) return;
//
//       if (adaptiveSize == null) {
//         debugPrint('BANNER: Adaptive size is null');
//
//         setState(() {
//           _loading = false;
//           _requested = false;
//           _failed = true;
//         });
//
//         return;
//       }
//
//       _size = adaptiveSize;
//
//       final BannerAd banner = BannerAd(
//         adUnitId: adUnitId,
//         size: adaptiveSize,
//         request: const AdRequest(),
//         listener: BannerAdListener(
//           onAdLoaded: (ad) {
//             debugPrint('BANNER: Ad loaded successfully');
//
//             if (!mounted) {
//               ad.dispose();
//               return;
//             }
//
//             setState(() {
//               _ad = ad as BannerAd;
//               _loaded = true;
//               _loading = false;
//               _failed = false;
//             });
//           },
//
//           onAdFailedToLoad: (ad, error) {
//             debugPrint('BANNER: Failed to load');
//             debugPrint('BANNER: Error code: ${error.code}');
//             debugPrint('BANNER: Error domain: ${error.domain}');
//             debugPrint('BANNER: Error message: ${error.message}');
//
//             ad.dispose();
//
//             if (!mounted) return;
//
//             setState(() {
//               _ad = null;
//               _loaded = false;
//               _loading = false;
//               _requested = false;
//               _failed = true;
//             });
//           },
//
//           onAdImpression: (ad) {
//             debugPrint('BANNER: Impression recorded');
//           },
//
//           onAdClicked: (ad) {
//             debugPrint('BANNER: Ad clicked');
//           },
//         ),
//       );
//
//       _ad = banner;
//
//       await banner.load();
//     } catch (e) {
//       debugPrint('BANNER: Exception while loading: $e');
//
//       if (!mounted) return;
//
//       setState(() {
//         _ad?.dispose();
//         _ad = null;
//         _loaded = false;
//         _loading = false;
//         _requested = false;
//         _failed = true;
//       });
//     }
//   }
//
//   @override
//   void dispose() {
//     debugPrint('BANNER: Widget disposed');
//
//     _ad?.dispose();
//     _ad = null;
//
//     super.dispose();
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     if (!AdConfig.bannerEnabled) {
//       return const SizedBox.shrink();
//     }
//
//     // Successfully loaded banner.
//     if (_loaded && _ad != null && _size != null) {
//       return Padding(
//         padding: const EdgeInsets.only(top: 10),
//         child: SizedBox(
//           width: _size!.width.toDouble(),
//           height: _size!.height.toDouble(),
//           child: AdWidget(key: ValueKey(_ad),ad: _ad!),
//         ),
//       );
//     }
//
//     // Failed request: do not show infinite shimmer.
//     if (_failed) {
//       return const SizedBox.shrink();
//     }
//
//     // Loading placeholder.
//     if (_loading || _requested) {
//       return Padding(
//         padding: const EdgeInsets.only(top: 10),
//         child: BannerAdShimmer(
//           isDark: _isDark,
//           surface: _isDark
//               ? const Color(0xFF12141F)
//               : const Color(0xFFF4F5FA),
//           height: _size?.height.toDouble() ?? 60,
//         ),
//       );
//     }
//
//     return const SizedBox.shrink();
//   }
// }

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../controller/theme_controller.dart';
import '../../widgets/shimmer/banner_ad_shimmer.dart';
import 'ad_config.dart';
import 'banner_ad_manager.dart';

class BannerAdService extends StatefulWidget {
  /// Har screen ka alag naam do, e.g. 'settings', 'home'.
  final String placement;

  const BannerAdService({super.key, required this.placement});

  @override
  State<BannerAdService> createState() => _BannerAdServiceState();
}

class _BannerAdServiceState extends State<BannerAdService> {
  bool get _isDark => Get.find<ThemeController>().isDarkMode.value;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final width = MediaQuery.sizeOf(context).width.truncate();
      BannerAdManager.instance.load(widget.placement, width);
    });
  }

  @override
  void dispose() {
    BannerAdManager.instance.release(widget.placement);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!AdConfig.bannerEnabled) return const SizedBox.shrink();

    final slot = BannerAdManager.instance.slot(widget.placement);

    return ValueListenableBuilder<BannerState>(
      valueListenable: slot.state,
      builder: (_, state, __) {
        final ad = slot.ad;
        final size = slot.size;

        if (state == BannerState.loaded && ad != null && size != null) {
          return Padding(
            padding: const EdgeInsets.only(top: 10),
            child: SizedBox(
              width: size.width.toDouble(),
              height: size.height.toDouble(),
              child: AdWidget(key: ValueKey(ad), ad: ad),
            ),
          );
        }

        if (state == BannerState.loading) {
          return Padding(
            padding: const EdgeInsets.only(top: 10),
            child: BannerAdShimmer(
              isDark: _isDark,
              surface:
              _isDark ? const Color(0xFF12141F) : const Color(0xFFF4F5FA),
              height: size?.height.toDouble() ?? 60,
            ),
          );
        }

        return const SizedBox.shrink();
      },
    );
  }
}
 