import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_config.dart';
import 'app_open_ad_service.dart';

/// One shared rewarded ad per [RewardedPlacement] for the whole app.
/// A preloaded ad survives screen changes, so leaving and re-entering the
/// game screen does not fire a new request.
class RewardedAdService {
  RewardedAdService._(this.placement);

  static final Map<RewardedPlacement, RewardedAdService> _instances = {};

  static RewardedAdService of(RewardedPlacement placement) =>
      _instances.putIfAbsent(placement, () => RewardedAdService._(placement));

  /// AdMob rewarded ads are valid for 1 hour; drop them a bit earlier.
  static const Duration _adExpiry = Duration(minutes: 55);

  final RewardedPlacement placement;

  RewardedAd? _rewardedAd;
  DateTime? _loadedAt;
  bool _isLoading = false;
  bool _isShowing = false;

  bool get isReady =>
      _rewardedAd != null &&
      _loadedAt != null &&
      DateTime.now().difference(_loadedAt!) < _adExpiry;

  String get _adUnitId => AdConfig.rewardedIdFor(placement);

  // Tracks which unit ID the loaded ad belongs to, so a Remote Config
  // change triggers a reload.
  String? _loadedAdUnitId;

  void loadAd() {
    if (!AdConfig.rewardedEnabled) {
      dispose();
      return;
    }

    final id = _adUnitId;
    if (id.isEmpty) return;

    // Unit ID changed, or the cached ad expired → drop it.
    if (_rewardedAd != null && (_loadedAdUnitId != id || !isReady)) dispose();

    if (_isLoading || _rewardedAd != null || _isShowing) return;

    _isLoading = true;
    _loadedAdUnitId = id;
    debugPrint('REWARDED[${placement.name}]: request started');

    RewardedAd.load(
      adUnitId: id,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _isLoading = false;
          _rewardedAd = ad;
          _loadedAt = DateTime.now();
          debugPrint('REWARDED[${placement.name}]: ready');
        },
        onAdFailedToLoad: (error) {
          _isLoading = false;
          debugPrint('REWARDED[${placement.name}]: load failed: $error');
        },
      ),
    );
  }

  void showAd({
    required VoidCallback onRewardEarned,
    required VoidCallback onUnavailable,
    VoidCallback? onClosedWithoutReward,
  }) {
    if (_isShowing) return;

    // Checked at show-time too: a preloaded rewarded ad must not appear
    // (or grant rewards) after ads were disabled remotely.
    if (!AdConfig.rewardedEnabled) {
      dispose();
      onUnavailable();
      return;
    }

    if (!isReady) {
      onUnavailable();
      loadAd();
      return;
    }

    final ad = _rewardedAd!;
    _rewardedAd = null;
    _loadedAt = null;
    _isShowing = true;
    AppOpenAdService.instance.suppress = true;

    var rewardEarned = false;

    void finish() {
      _isShowing = false;
      AppOpenAdService.instance.releaseSuppress();
      loadAd(); // preload the next one
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        finish();
        // The reward is handed over only now. Granting it while the ad still
        // covers the game would let the countdown run behind the ad.
        if (rewardEarned) {
          onRewardEarned();
        } else {
          onClosedWithoutReward?.call();
        }
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('REWARDED[${placement.name}]: failed to show: $error');
        ad.dispose();
        finish();
        if (rewardEarned) {
          onRewardEarned();
        } else {
          onUnavailable();
        }
      },
    );

    ad.show(
      onUserEarnedReward: (ad, reward) {
        rewardEarned = true;
      },
    );
  }

  /// Call after Remote Config values change to drop stale ads and reload
  /// with the correct ID.
  void onRemoteConfigUpdated() {
    final id = _adUnitId;

    if (!AdConfig.rewardedEnabled || id.isEmpty) {
      dispose();
      return;
    }

    if (_loadedAdUnitId != null && _loadedAdUnitId != id) {
      dispose();
      loadAd();
    }
  }

  void dispose() {
    _rewardedAd?.dispose();
    _rewardedAd = null;
    _loadedAt = null;
    _loadedAdUnitId = null;
  }
}
