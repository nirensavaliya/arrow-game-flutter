import 'dart:io';

import 'package:flutter/foundation.dart';

import '../remote_config_service.dart';

/// Which rewarded ad unit a placement uses.
enum RewardedPlacement {
  /// Normal mode: hints, restarts, continue.
  standard,

  /// Timed Challenge + Speed Run (shared ID).
  timer,

  /// Coin multiplier shown after a win (all modes).
  bonus,
}

class AdConfig {
  AdConfig._();

  static void printAdConfiguration() {
    debugPrint('========== AD CONFIG ==========');
    debugPrint('kDebugMode: $kDebugMode');
    debugPrint('kReleaseMode: $kReleaseMode');
    debugPrint('adsEnabled: $adsEnabled');
    debugPrint('interstitialEnabled: $interstitialEnabled');
    debugPrint('rewardedEnabled: $rewardedEnabled');
    debugPrint('bannerEnabled: $bannerEnabled');
    debugPrint('appOpenEnabled: $appOpenEnabled');
    debugPrint('useTestIds: $_useTestIds');
    debugPrint('Interstitial ID: $interstitialId');
    debugPrint('Rewarded ID: $rewardedId');
    debugPrint('Banner ID: $bannerId');
    debugPrint('App Open ID: $appOpenId');
    debugPrint('==============================');
  }

  static RemoteConfigService get _rc => RemoteConfigService.instance;

  // ==================== AD CONTROL ====================

  // Master switch: false = NO ads at all.
  static bool get adsEnabled => _rc.adsEnabled;

  // Interstitials allowed = master switch AND interstitial switch.
  static bool get interstitialEnabled =>
      _rc.adsEnabled && _rc.interstitialEnabled;

  // Rewarded ads allowed = master switch AND rewarded switch.
  static bool get rewardedEnabled => _rc.adsEnabled && _rc.rewardedEnabled;

  // Banners allowed = master switch AND banner switch.
  static bool get bannerEnabled => _rc.adsEnabled && _rc.bannerEnabled;

  // App open ads allowed = master switch AND app open switch.
  static bool get appOpenEnabled => _rc.adsEnabled && _rc.appOpenEnabled;

  // Hint ads allowed = master + rewarded + hint switch.
  static bool get rewardedHintEnabled =>
      _rc.adsEnabled && _rc.rewardedEnabled && _rc.rewardedHintEnabled;

  // Restart ads allowed = master + rewarded + restart switch.
  static bool get rewardedRestartEnabled =>
      _rc.adsEnabled && _rc.rewardedEnabled && _rc.rewardedRestartEnabled;

  // Bonus (x1.2 / x1.5) ads allowed = master + rewarded + bonus switch.
  static bool get rewardedBonusEnabled =>
      _rc.adsEnabled && _rc.rewardedEnabled && _rc.rewardedBonusEnabled;

  // Continue ads allowed = master + rewarded + continue switch.
  static bool get rewardedContinueEnabled =>
      _rc.adsEnabled && _rc.rewardedEnabled && _rc.rewardedContinueEnabled;

  // Splash interstitial = master + interstitial + splash switch.
  static bool get splashInterstitialEnabled =>
      interstitialEnabled && _rc.splashAdEnabled;

  // Onboarding interstitial = master + interstitial + onboarding switch.
  static bool get onboardingInterstitialEnabled =>
      interstitialEnabled && _rc.onboardingAdEnabled;

  // After-level interstitial = master + interstitial + level switch.
  static bool get levelCompleteInterstitialEnabled =>
      interstitialEnabled && _rc.levelCompleteAdEnabled;

  /// Automatic: debug and profile builds use TEST ids.
  /// Only a real release build uses the REAL ids from Remote Config.
  static bool get _useTestIds => !kReleaseMode;

  static String get interstitialId {
    if (_useTestIds) {
      return Platform.isAndroid
          ? _rc.testInterstitialIdAndroid
          : _rc.testInterstitialIdIos;
    }

    return Platform.isAndroid
        ? _rc.interstitialIdAndroid
        : _rc.interstitialIdIos;
  }

  static String get rewardedId {
    if (_useTestIds) {
      return Platform.isAndroid
          ? _rc.testRewardedIdAndroid
          : _rc.testRewardedIdIos;
    }

    return Platform.isAndroid ? _rc.rewardedIdAndroid : _rc.rewardedIdIos;
  }

  static String get bannerId {
    if (_useTestIds) {
      return Platform.isAndroid ? _rc.testBannerIdAndroid : _rc.testBannerIdIos;
    }
    return Platform.isAndroid ? _rc.bannerIdAndroid : _rc.bannerIdIos;
  }

  static String get appOpenId {
    if (_useTestIds) {
      return Platform.isAndroid
          ? _rc.testAppOpenIdAndroid
          : _rc.testAppOpenIdIos;
    }
    return Platform.isAndroid ? _rc.appOpenIdAndroid : _rc.appOpenIdIos;
  }

  static String rewardedIdFor(RewardedPlacement placement) {
    final isAndroid = Platform.isAndroid;
    String id;

    switch (placement) {
      case RewardedPlacement.timer:
        id = _useTestIds
            ? (isAndroid
                  ? _rc.testRewardedTimerIdAndroid
                  : _rc.testRewardedTimerIdIos)
            : (isAndroid ? _rc.rewardedTimerIdAndroid : _rc.rewardedTimerIdIos);
        break;
      case RewardedPlacement.bonus:
        id = _useTestIds
            ? (isAndroid
                  ? _rc.testRewardedBonusIdAndroid
                  : _rc.testRewardedBonusIdIos)
            : (isAndroid ? _rc.rewardedBonusIdAndroid : _rc.rewardedBonusIdIos);
        break;
      case RewardedPlacement.standard:
        id = rewardedId;
        break;
    }

    // If a new ID is not set in Remote Config yet, fall back to the
    // original rewarded ID so nothing breaks.
    return id.isNotEmpty ? id : rewardedId;
  }

  /// Native ads allowed = master switch AND native switch.
  static bool get nativeEnabled => _rc.adsEnabled && _rc.nativeEnabled;

  static String get nativeId {
    if (_useTestIds) {
      return Platform.isAndroid ? _rc.testNativeIdAndroid : _rc.testNativeIdIos;
    }
    return Platform.isAndroid ? _rc.nativeIdAndroid : _rc.nativeIdIos;
  }
}
