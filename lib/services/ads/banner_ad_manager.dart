import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_config.dart';

enum BannerState { idle, loading, loaded, failed }

class BannerSlot {
  final ValueNotifier<BannerState> state = ValueNotifier(BannerState.idle);
  BannerAd? ad;
  AdSize? size;
  DateTime? lastFailAt;
  DateTime? loadedAt;
}

class BannerAdManager {
  BannerAdManager._();
  static final BannerAdManager instance = BannerAdManager._();

  // Fail hone ke baad itne time tak naya request nahi jayega.
  static const Duration _cooldown = Duration(seconds: 20);

  // A loaded banner is reused when the same screen re-opens within this
  // window, instead of firing a new request on every screen open.
  // (While visible, AdMob's own refresh rate — set in the AdMob console —
  // keeps refreshing it.)
  static const Duration _reuseWindow = Duration(minutes: 3);

  final Map<String, BannerSlot> _slots = {};

  BannerSlot slot(String placement) =>
      _slots.putIfAbsent(placement, () => BannerSlot());

  /// Screen khulte waqt call karo.
  Future<void> load(String placement, int width) async {
    if (!AdConfig.bannerEnabled || AdConfig.bannerId.isEmpty || width <= 0) {
      return;
    }

    final s = slot(placement);

    // Loaded ad reuse hoga (jo bahu junu na hoy).
    if (s.ad != null && s.state.value == BannerState.loaded) {
      final at = s.loadedAt;
      if (at != null && DateTime.now().difference(at) < _reuseWindow) {
        debugPrint('BANNER[$placement]: cached ad reused');
        return;
      }
      s.ad?.dispose();
      s.ad = null;
      s.state.value = BannerState.idle;
    }
    if (s.state.value == BannerState.loading) return;

    final last = s.lastFailAt;
    if (last != null && DateTime.now().difference(last) < _cooldown) {
      debugPrint('BANNER[$placement]: cooldown active, request skipped');
      return;
    }

    await _request(placement, width);
  }

  Future<void> _request(String placement, int width) async {
    final s = slot(placement);
    s.state.value = BannerState.loading;
    debugPrint('BANNER[$placement]: request started '
        '(unit: ${AdConfig.bannerId})');

    try {
      final size = s.size ??
          await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(width);

      if (size == null) {
        debugPrint('BANNER[$placement]: adaptive size is null');
        _markFailed(s);
        return;
      }
      s.size = size;

      final banner = BannerAd(
        adUnitId: AdConfig.bannerId,
        size: size,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (ad) {
            s.ad = ad as BannerAd;
            s.lastFailAt = null;
            s.loadedAt = DateTime.now();
            s.state.value = BannerState.loaded;
            debugPrint('BANNER[$placement]: ✅ LOADED SUCCESSFULLY '
                '(${size.width}x${size.height}, '
                'adapter: ${ad.responseInfo?.mediationAdapterClassName}, '
                'responseId: ${ad.responseInfo?.responseId})');
          },
          onAdFailedToLoad: (ad, error) {
            debugPrint('BANNER[$placement]: ❌ FAILED '
                'code=${error.code}, domain=${error.domain}, '
                'message=${error.message}');
            ad.dispose();
            s.ad = null;
            _markFailed(s);
          },
          onAdImpression: (_) =>
              debugPrint('BANNER[$placement]: impression recorded'),
          onAdClicked: (_) =>
              debugPrint('BANNER[$placement]: ad clicked'),
        ),
      );

      await banner.load();
    } catch (e) {
      debugPrint('BANNER[$placement]: exception $e');
      _markFailed(s);
    }
  }

  void _markFailed(BannerSlot s) {
    s.lastFailAt = DateTime.now();
    s.state.value = BannerState.failed;
  }

  /// Sirf tab jab ad hamesha ke liye hatana ho (e.g. premium user).
  void disposePlacement(String placement) {
    final s = _slots.remove(placement);
    s?.ad?.dispose();
    s?.state.dispose();
  }

  /// Screen band thay tyare call thay. Ad dispose NATHI thatu: [_reuseWindow]
  /// ni andar screen pachhi khule to e j ad reuse thay; pachhi [load]
  /// junu ad dispose kari navi request kare chhe.
  void release(String placement) {
    // Intentionally keeps the loaded ad cached.
  }
}