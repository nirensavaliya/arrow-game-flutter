import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_config.dart';
import 'app_open_ad_service.dart';

/// App-wide interstitial. Splash, onboarding and game screen all share ONE
/// instance, so a preloaded ad is never thrown away when a screen closes —
/// it simply waits (up to [_adExpiry]) for the next placement to show it.
class InterstitialAdService {
  InterstitialAdService._();
  static final InterstitialAdService instance = InterstitialAdService._();

  /// AdMob interstitials are valid for 1 hour; drop them a bit earlier.
  static const Duration _adExpiry = Duration(minutes: 55);

  InterstitialAd? _ad;
  DateTime? _loadedAt;
  bool _isLoading = false;
  bool _isShowing = false;
  Completer<void>? _loadWaiter;

  String get _adUnitId => AdConfig.interstitialId;

  // Detect when Remote Config flips the unit ID and reload accordingly.
  String? _loadedAdUnitId;

  bool get isReady =>
      _ad != null &&
      _loadedAt != null &&
      DateTime.now().difference(_loadedAt!) < _adExpiry;

  void loadAd() {
    if (!AdConfig.interstitialEnabled) {
      dispose();
      return;
    }

    final id = _adUnitId;
    if (id.isEmpty) return;

    // Unit ID changed, or the cached ad expired → drop it.
    if (_ad != null && (_loadedAdUnitId != id || !isReady)) dispose();

    if (_isLoading || _ad != null || _isShowing) return;

    _isLoading = true;
    _loadedAdUnitId = id;
    debugPrint('INTERSTITIAL: request started');

    InterstitialAd.load(
      adUnitId: id,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _isLoading = false;
          _ad = ad;
          _loadedAt = DateTime.now();
          _completeWaiter();
          debugPrint('INTERSTITIAL: loaded');
        },
        onAdFailedToLoad: (error) {
          _isLoading = false;
          _completeWaiter();
          debugPrint('INTERSTITIAL: load failed: $error');
        },
      ),
    );
  }

  void _completeWaiter() {
    final w = _loadWaiter;
    _loadWaiter = null;
    if (w != null && !w.isCompleted) w.complete();
  }

  /// Waits until an ad is ready, the request fails, or [timeout] passes.
  /// Returns true if an ad is ready to show.
  Future<bool> waitUntilReady(Duration timeout) async {
    if (isReady) return true;
    if (!_isLoading) loadAd();
    if (!_isLoading) return isReady;

    _loadWaiter ??= Completer<void>();
    try {
      await _loadWaiter!.future.timeout(timeout);
    } on TimeoutException {
      // fall through
    }
    return isReady;
  }

  /// Shows the ad if one is ready.
  /// [onDone] is always called once, after the ad closes,
  /// or immediately if no ad is available.
  void show({required VoidCallback onDone}) {
    // Checked at show-time too: a preloaded ad must not appear after ads
    // were disabled remotely.
    if (!AdConfig.interstitialEnabled) {
      dispose();
      onDone();
      return;
    }

    if (_isShowing) {
      onDone();
      return;
    }

    if (!isReady) {
      loadAd();
      onDone();
      return;
    }

    final ad = _ad!;
    _ad = null;
    _loadedAt = null;
    _isShowing = true;
    AppOpenAdService.instance.suppress = true;

    void finish() {
      _isShowing = false;
      AppOpenAdService.instance.releaseSuppress();
      loadAd(); // preload the next one
      onDone();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        finish();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('INTERSTITIAL: failed to show: $error');
        ad.dispose();
        finish();
      },
    );

    ad.show();
  }

  /// Call this after Remote Config values change.
  void onRemoteConfigUpdated() {
    final id = _adUnitId;

    if (!AdConfig.interstitialEnabled || id.isEmpty) {
      dispose();
      return;
    }

    if (_loadedAdUnitId != null && _loadedAdUnitId != id) {
      dispose();
      loadAd();
    }
  }

  void dispose() {
    _ad?.dispose();
    _ad = null;
    _loadedAt = null;
    _loadedAdUnitId = null;
  }
}
