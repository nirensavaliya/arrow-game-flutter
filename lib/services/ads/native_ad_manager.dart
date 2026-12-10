import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_config.dart';

enum NativeState { idle, loading, loaded, failed }

class NativeSlot {
  final ValueNotifier<NativeState> state = ValueNotifier(NativeState.idle);
  NativeAd? ad;
  DateTime? loadedAt;
  DateTime? lastFailAt;
  DateTime lastUsedAt = DateTime.now();

  /// How many widgets currently show this slot (0 or 1 in practice).
  int mounted = 0;
}

/// Caches native ads per placement key, so a widget that is rebuilt —
/// e.g. scrolled out of a lazy list and back in, or a screen re-opened —
/// reuses the already loaded ad instead of firing a new request.
class NativeAdManager {
  NativeAdManager._();
  static final NativeAdManager instance = NativeAdManager._();

  /// Native ads are valid for 1 hour; drop them a bit earlier.
  static const Duration _adExpiry = Duration(minutes: 55);

  /// After a failure (usually no-fill) do not retry the same slot this soon.
  static const Duration _failCooldown = Duration(seconds: 60);

  /// Max cached ads kept in memory; the least recently used idle one goes.
  static const int _maxCached = 8;

  final Map<String, NativeSlot> _slots = {};

  NativeSlot slot(String key) => _slots.putIfAbsent(key, () => NativeSlot());

  bool _isFresh(NativeSlot s) =>
      s.ad != null &&
      s.loadedAt != null &&
      DateTime.now().difference(s.loadedAt!) < _adExpiry;

  /// [key] must include everything baked into the ad (placement + theme),
  /// because the template style cannot be changed after loading.
  void load(String key, NativeTemplateStyle Function() style) {
    final s = slot(key);
    s.lastUsedAt = DateTime.now();

    if (!AdConfig.nativeEnabled || AdConfig.nativeId.isEmpty) {
      s.state.value = NativeState.failed;
      return;
    }

    if (s.state.value == NativeState.loading) return;

    if (s.state.value == NativeState.loaded) {
      if (_isFresh(s)) {
        debugPrint('NATIVE[$key]: cached ad reused');
        return;
      }
      // Expired: only replace it while nobody is showing it.
      if (s.mounted > 0) return;
      _disposeAd(s);
    }

    final lastFail = s.lastFailAt;
    if (lastFail != null &&
        DateTime.now().difference(lastFail) < _failCooldown) {
      s.state.value = NativeState.failed;
      return;
    }

    _evictIfNeeded();

    s.state.value = NativeState.loading;
    debugPrint('NATIVE[$key]: request started');

    final ad = NativeAd(
      adUnitId: AdConfig.nativeId,
      request: const AdRequest(),
      nativeTemplateStyle: style(),
      listener: NativeAdListener(
        onAdLoaded: (ad) {
          if (_slots[key] != s) {
            ad.dispose();
            return;
          }
          s.ad = ad as NativeAd;
          s.loadedAt = DateTime.now();
          s.lastFailAt = null;
          s.state.value = NativeState.loaded;
          debugPrint('NATIVE[$key]: loaded');
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          debugPrint('NATIVE[$key]: failed code=${error.code} '
              'message=${error.message}');
          s.ad = null;
          s.lastFailAt = DateTime.now();
          s.state.value = NativeState.failed;
        },
        onAdImpression: (_) => debugPrint('NATIVE[$key]: impression'),
        onAdClicked: (_) => debugPrint('NATIVE[$key]: clicked'),
      ),
    );

    ad.load();
  }

  void attach(String key) => slot(key).mounted++;

  void detach(String key) {
    final s = _slots[key];
    if (s == null) return;
    s.mounted = (s.mounted - 1).clamp(0, 1 << 30);
    s.lastUsedAt = DateTime.now();
  }

  void _evictIfNeeded() {
    final loaded = _slots.entries
        .where((e) => e.value.ad != null && e.value.mounted == 0)
        .toList()
      ..sort((a, b) => a.value.lastUsedAt.compareTo(b.value.lastUsedAt));

    var count = _slots.values.where((s) => s.ad != null).length;
    for (final e in loaded) {
      if (count < _maxCached) break;
      _disposeAd(e.value);
      e.value.state.value = NativeState.idle;
      count--;
    }
  }

  void _disposeAd(NativeSlot s) {
    s.ad?.dispose();
    s.ad = null;
    s.loadedAt = null;
  }
}
