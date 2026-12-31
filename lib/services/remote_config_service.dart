import 'dart:io';

import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Centralized Firebase Remote Config for Arrow Escape.
///
/// Initialize this service before creating GameController:
///   await RemoteConfigService.instance.initialize();
///
/// Publish matching parameter names in Firebase Console > Remote Config.
class RemoteConfigService {
  RemoteConfigService._();

  static final RemoteConfigService instance = RemoteConfigService._();

  FirebaseRemoteConfig get _remoteConfig => FirebaseRemoteConfig.instance;

  String _appVersion = '';

  bool _initialized = false;

  bool get isInitialized => _initialized;

  static const Map<String, dynamic> _defaults = <String, dynamic>{
    // ==================== AD CONTROL ====================

    /// Master switch: false = no ads shown at all.
    'ads_enabled': '',

    /// Per-type switches (only matter when ads_enabled is true).
    'interstitial_enabled': '',
    'rewarded_enabled': '',
    'banner_enabled': '',

    /// REAL ad unit IDs (used only in release builds).
    /// Leave empty here; set the real values in Firebase Console.
    'interstitial_id_android': '',
    'interstitial_id_ios': '',
    'rewarded_id_android': '',
    'rewarded_id_ios': '',
    'banner_id_android': '',
    'banner_id_ios': '',

    'test_interstitial_id_android': '',
    'test_interstitial_id_ios': '',
    'test_rewarded_id_android': '',
    'test_rewarded_id_ios': '',
    'test_banner_id_android': '',
    'test_banner_id_ios': '',

    // ==================== Rewarded placements ====================
    // Timer ID is shared by Timed Challenge + Speed Run.
    'rewarded_timer_id_android': '',
    'rewarded_timer_id_ios': '',
    'rewarded_bonus_id_android': '',
    'rewarded_bonus_id_ios': '',

    'test_rewarded_timer_id_android': '',
    'test_rewarded_timer_id_ios': '',
    'test_rewarded_bonus_id_android': '',
    'test_rewarded_bonus_id_ios': '',

    // Ads are shown only if app version is within [min, max] (inclusive).
    // Empty = no limit. Format: 1.2.3
    'ads_min_version_android': '',
    'ads_max_version_android': '',
    'ads_min_version_ios': '',
    'ads_max_version_ios': '',

    // ==================== APP OPEN ADS ====================
    // Use real booleans for new keys. Your existing '' bool defaults
    // would throw on `_defaults[key] as bool` before initialize() finishes.
    'appopenads_enabled': '',
    'appopenads_id_android': '',
    'appopenads_id_ios': '',
    'test_appopenads_id_android': '',
    'test_appopenads_id_ios': '',

    // Minimum seconds the app must stay in background before showing.
    'appopenads_min_background_seconds': '',
    // Minimum seconds between two app open ads.
    'appopenads_cooldown_seconds': '',

    // ==================== NATIVE ADS ====================
    'native_enabled': '',
    'native_id_android': '',
    'native_id_ios': '',
    'test_native_id_android': '',
    'test_native_id_ios': '',
    // Show one native ad after every N Level. 0 = never.
    'native_every_levels': '',
    // Per-screen native ad switches.
    'native_language_enabled': '',
    'native_language_selection_enabled': '',

    // ==================== FORCE UPDATE ====================
    // All empty on purpose. Set the real values in Firebase Console.
    'force_update_enabled': '',
    'min_version_android': '',
    'min_version_ios': '',
    'update_url_android': '',
    'update_url_ios': '',

    // Newest version in the store. Older installs are offered it once a day
    // and may keep playing. Empty = no offer. Format: 1.2.3
    'latest_version_android': '',
    'latest_version_ios': '',

    // ==================== Restarts ====================
    'initial_restarts': 5,
    'restarts_per_ad': 5,

    // ==================== Rewarded: per-feature switches ====================
    // Only matter when ads_enabled AND rewarded_enabled are true.
    // false = that feature is free/unlimited and shows no ad.
    'rewarded_hint_enabled': '',
    'rewarded_restart_enabled': '',
    'rewarded_bonus_enabled': '', // NEW: x1.2 / x1.5 coin bonus after win
    'rewarded_continue_enabled': '', // NEW: Watch Ad & Continue
    // ==================== PLACEMENT AD SWITCHES ====================
    'splash_ad_enabled': '',
    'onboarding_ad_enabled': '',
    'level_complete_ad_enabled': '',

    // ==================== Hints / Ads ====================
    'initial_hints': 0,
    'hints_per_ad': 1,
    'hint_coin_price': 50,
    'interstitial_every_levels': 5,

    // ==================== Coins ====================
    'combo_coins_4': 2,
    'combo_coins_5': 3,
    'combo_coins_7': 4,
    'combo_coins_10': 5,

    // ==================== Daily reward ====================
    'daily_reward_enabled': true,
    'daily_puzzle_enabled': true,
    'daily_puzzle_coins': 50,

    // Themes screen: coins for watching a rewarded ad.
    'coins_ad_enabled': true,
    'coins_ad_reward': 50,
    'coins_ad_daily_limit': 5,

    // A streak missed by one day can be kept by watching a rewarded ad.
    'streak_save_enabled': true,

    // ==================== Rewarded Ad - Continue ====================
    'continue_lives': 2,
    'ad_continue_time_fraction': 0.5,

    // ==================== Master Arrow ====================
    // master_every_levels: a master arrow appears every N levels. 0 = disabled.
    'master_every_levels': 5,
    'master_bonus_min': 4,
    'master_bonus_max': 5,
  };

  Future<void> initialize() async {
    await _remoteConfig.setDefaults(_defaults);

    await _remoteConfig.setConfigSettings(
      RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 10),
        minimumFetchInterval: const Duration(seconds: 2),
      ),
    );

    try {
      final info = await PackageInfo.fromPlatform();
      _appVersion = info.version; // e.g. 1.0.5 (without build number)
    } catch (_) {}

    try {
      await _remoteConfig.fetchAndActivate();
    } catch (error) {
      // Keep using local defaults if fetch fails.
      // Do not prevent the game from starting.
    }

    _initialized = true;
  }

  // ==================== Safe getters ====================

  int _int(String key) => _initialized
      ? _remoteConfig.getInt(key)
      : (_defaults[key] as num).toInt();

  double _double(String key) => _initialized
      ? _remoteConfig.getDouble(key)
      : (_defaults[key] as num).toDouble();

  bool _bool(String key) =>
      _initialized ? _remoteConfig.getBool(key) : _defaults[key] == true;

  String _string(String key) => _initialized
      ? _remoteConfig.getString(key).trim()
      : (_defaults[key] as String).trim();

  // ==================== Ads version range ====================

  String get adsMinVersion => Platform.isIOS
      ? _string('ads_min_version_ios')
      : _string('ads_min_version_android');

  String get adsMaxVersion => Platform.isIOS
      ? _string('ads_max_version_ios')
      : _string('ads_max_version_android');

  // Returns <0 if a<b, 0 if equal, >0 if a>b.
  int _compareVersions(String a, String b) {
    final pa = a.split('.').map((e) => int.tryParse(e.trim()) ?? 0).toList();
    final pb = b.split('.').map((e) => int.tryParse(e.trim()) ?? 0).toList();
    final len = pa.length > pb.length ? pa.length : pb.length;
    for (var i = 0; i < len; i++) {
      final x = i < pa.length ? pa[i] : 0;
      final y = i < pb.length ? pb[i] : 0;
      if (x != y) return x.compareTo(y);
    }
    return 0;
  }

  /// True if the current app version is inside [min, max].
  bool get adsAllowedForCurrentVersion {
    if (_appVersion.isEmpty) return true; // can't detect -> don't block
    final min = adsMinVersion;
    final max = adsMaxVersion;
    if (min.isNotEmpty && _compareVersions(_appVersion, min) < 0) return false;
    if (max.isNotEmpty && _compareVersions(_appVersion, max) > 0) return false;
    return true;
  }

  // ==================== AD CONTROL ====================

  // Master switch: if false, NO ads are shown anywhere in the app.
  // Master switch + version range.
  bool get adsEnabled => _bool('ads_enabled') && adsAllowedForCurrentVersion;

  // Interstitial switch (also requires adsEnabled).
  bool get interstitialEnabled => _bool('interstitial_enabled');

  // Rewarded switch (also requires adsEnabled).
  bool get rewardedEnabled => _bool('rewarded_enabled');

  // Banner switch (also requires adsEnabled).
  bool get bannerEnabled => _bool('banner_enabled');

  // Real ad unit IDs from Remote Config.
  String get interstitialIdAndroid => _string('interstitial_id_android');

  String get interstitialIdIos => _string('interstitial_id_ios');

  String get rewardedIdAndroid => _string('rewarded_id_android');

  String get rewardedIdIos => _string('rewarded_id_ios');

  String get bannerIdAndroid => _string('banner_id_android');

  String get bannerIdIos => _string('banner_id_ios');

  // Rewarded - Timed Challenge + Speed Run
  String get rewardedTimerIdAndroid => _string('rewarded_timer_id_android');

  String get rewardedTimerIdIos => _string('rewarded_timer_id_ios');

  String get testRewardedTimerIdAndroid =>
      _string('test_rewarded_timer_id_android');

  String get testRewardedTimerIdIos => _string('test_rewarded_timer_id_ios');

  // Rewarded - coin bonus (x1.2 / x1.5) after a win
  String get rewardedBonusIdAndroid => _string('rewarded_bonus_id_android');

  String get rewardedBonusIdIos => _string('rewarded_bonus_id_ios');

  String get testRewardedBonusIdAndroid =>
      _string('test_rewarded_bonus_id_android');

  String get testRewardedBonusIdIos => _string('test_rewarded_bonus_id_ios');

  // Test ad unit IDs from Remote Config.
  String get testInterstitialIdAndroid =>
      _string('test_interstitial_id_android');

  String get testInterstitialIdIos => _string('test_interstitial_id_ios');

  String get testRewardedIdAndroid => _string('test_rewarded_id_android');

  String get testRewardedIdIos => _string('test_rewarded_id_ios');

  String get testBannerIdAndroid => _string('test_banner_id_android');

  String get testBannerIdIos => _string('test_banner_id_ios');

  // App open switch (also requires adsEnabled).
  bool get appOpenEnabled => _bool('appopenads_enabled');

  String get appOpenIdAndroid => _string('appopenads_id_android');

  String get appOpenIdIos => _string('appopenads_id_ios');

  String get testAppOpenIdAndroid => _string('test_appopenads_id_android');

  String get testAppOpenIdIos => _string('test_appopenads_id_ios');

  int get appOpenMinBackgroundSeconds =>
      _int('appopenads_min_background_seconds').clamp(0, 3600).toInt();

  int get appOpenCooldownSeconds =>
      _int('appopenads_cooldown_seconds').clamp(0, 3600).toInt();

  // ==================== Native ads ====================
  // Native switch (also requires adsEnabled).
  bool get nativeEnabled => _bool('native_enabled');

  String get nativeIdAndroid => _string('native_id_android');

  String get nativeIdIos => _string('native_id_ios');

  String get testNativeIdAndroid => _string('test_native_id_android');

  String get testNativeIdIos => _string('test_native_id_ios');

  int get nativeEveryLevel =>
      _int('native_every_levels').clamp(0, 1000).toInt();

  // Per-screen native switches (also require adsEnabled + nativeEnabled).
  bool get nativeLanguageEnabled => _bool('native_language_enabled');

  bool get nativeLanguageSelectionEnabled =>
      _bool('native_language_selection_enabled');

  // ==================== Force Update ====================

  bool get forceUpdateEnabled => _bool('force_update_enabled');

  String get minVersionAndroid => _string('min_version_android');

  String get minVersionIos => _string('min_version_ios');

  String get latestVersionAndroid => _string('latest_version_android');

  String get latestVersionIos => _string('latest_version_ios');

  String get updateUrlAndroid => _string('update_url_android');

  String get updateUrlIos => _string('update_url_ios');

  // ==================== Restarts ====================

  // Restarts a new player starts with.
  int get initialRestarts => _int('initial_restarts').clamp(0, 999).toInt();

  // Rewarded ads for restarts (also requires adsEnabled + rewardedEnabled).
  bool get rewardedRestartEnabled => _bool('rewarded_restart_enabled');

  // Restarts granted after watching a rewarded ad.
  int get restartsPerAd => _int('restarts_per_ad').clamp(0, 999).toInt();

  // ==================== Hints / Ads ====================

  int get initialHints => _int('initial_hints');

  int get hintsPerAd => _int('hints_per_ad');

  /// Coins for one hint. 0 turns buying hints off.
  int get hintCoinPrice => _int('hint_coin_price').clamp(0, 9999).toInt();

  // Rewarded ads for hints (also requires adsEnabled + rewardedEnabled).
  bool get rewardedHintEnabled => _bool('rewarded_hint_enabled');

  int get interstitialEveryLevels => _int('interstitial_every_levels');

  // ==================== Coins ====================

  int get comboCoins4 => _int('combo_coins_4');

  int get comboCoins5 => _int('combo_coins_5');

  int get comboCoins7 => _int('combo_coins_7');

  int get comboCoins10 => _int('combo_coins_10');

  // ==================== Rewarded Ad - Continue ====================

  int get continueLives => _int('continue_lives');

  double get adContinueTimeFraction =>
      _double('ad_continue_time_fraction').clamp(0.05, 1.0).toDouble();

  // Rewarded ads for the post-win coin bonus (also requires adsEnabled + rewardedEnabled).
  bool get rewardedBonusEnabled => _bool('rewarded_bonus_enabled');

  // Rewarded ads for "Watch Ad & Continue" (also requires adsEnabled + rewardedEnabled).
  bool get rewardedContinueEnabled => _bool('rewarded_continue_enabled');

  Future<bool> fetchAndActivate() => _remoteConfig.fetchAndActivate();

  // ==================== Daily reward ====================

  bool get dailyRewardEnabled => _bool('daily_reward_enabled');

  bool get dailyPuzzleEnabled => _bool('daily_puzzle_enabled');

  bool get coinsAdEnabled => _bool('coins_ad_enabled');

  int get coinsAdReward => _int('coins_ad_reward').clamp(0, 999).toInt();

  int get coinsAdDailyLimit =>
      _int('coins_ad_daily_limit').clamp(0, 100).toInt();

  bool get streakSaveEnabled => _bool('streak_save_enabled');

  int get dailyPuzzleCoins => _int('daily_puzzle_coins').clamp(0, 999).toInt();

  // ==================== Master Arrow ====================

  /// A master arrow appears every N levels. 0 turns the feature off.
  int get masterEveryLevels =>
      _int('master_every_levels').clamp(0, 999).toInt();

  /// Minimum number of extra arrows a master arrow clears.
  int get masterBonusMin => _int('master_bonus_min').clamp(1, 50).toInt();

  /// Maximum number of extra arrows a master arrow clears.
  /// Never lower than the minimum, even if Remote Config is set wrong.
  int get masterBonusMax {
    final max = _int('master_bonus_max').clamp(1, 50).toInt();
    return max < masterBonusMin ? masterBonusMin : max;
  }

  // Per-placement interstitial switches (also require adsEnabled + interstitialEnabled).
  bool get splashAdEnabled => _bool('splash_ad_enabled');

  bool get onboardingAdEnabled => _bool('onboarding_ad_enabled');

  bool get levelCompleteAdEnabled => _bool('level_complete_ad_enabled');
}
