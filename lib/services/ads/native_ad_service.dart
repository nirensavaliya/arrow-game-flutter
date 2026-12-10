import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../widgets/shimmer/native_ad_shimmer.dart';
import 'ad_config.dart';
import 'native_ad_manager.dart';

/// Self-loading native ad card.
///
/// Loading  -> Shows shimmer.
/// Loaded   -> Shows native ad.
/// Failed   -> Collapses completely.
/// Disabled -> Collapses completely.
class NativeAdService extends StatefulWidget {
  /// Unique name of this ad slot, e.g. 'language', 'level-normal-2'.
  /// Loaded ads are cached per placement (+ theme) and reused.
  final String placement;
  final Color accent;
  final bool isDark;
  final Color surface;
  final Color textPrimary;
  final Color textSecondary;

  const NativeAdService({
    super.key,
    required this.placement,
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
  String? _key;

  /// Polls until the slot is really on screen before requesting an ad.
  Timer? _visibilityTimer;
  int _visibleTicks = 0;

  /// True while waiting for the slot to scroll into view (shows shimmer).
  bool _waitingForVisibility = false;

  // The template style is baked into the ad, so theme is part of the key.
  String get _cacheKey =>
      '${widget.placement}|${widget.isDark ? 'dark' : 'light'}';

  @override
  void initState() {
    super.initState();
    _attach();
  }

  @override
  void didUpdateWidget(covariant NativeAdService oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_cacheKey != _key) {
      _stopWaiting();
      NativeAdManager.instance.detach(_key!);
      _attach();
    }
  }

  void _attach() {
    final key = _cacheKey;
    _key = key;
    final manager = NativeAdManager.instance;
    manager.attach(key);

    final slot = manager.slot(key);
    final hasAdOrRequest =
        slot.ad != null || slot.state.value == NativeState.loading;

    // Ads off, or an ad is already cached / on its way: no need to wait.
    if (!AdConfig.nativeEnabled || hasAdOrRequest) {
      manager.load(key, _style);
      return;
    }

    // Otherwise request only once the slot is actually on screen. Lists
    // build (and keep alive) slots far below the viewport; requesting for
    // all of them fires ads nobody sees and drags the show rate down.
    _waitingForVisibility = true;
    _visibleTicks = 0;
    _visibilityTimer =
        Timer.periodic(const Duration(milliseconds: 250), (_) => _checkVisible());
  }

  void _checkVisible() {
    if (!mounted) return _stopWaiting();

    if (_isOnScreen()) {
      // On screen for ~1 second: the user stopped here, not flinging past.
      if (++_visibleTicks >= 4) {
        _stopWaiting();
        setState(() {});
        NativeAdManager.instance.load(_key!, _style);
      }
    } else {
      _visibleTicks = 0;
    }
  }

  bool _isOnScreen() {
    // Covered by another route (e.g. the game screen on top).
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return false;

    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return false;

    final top = box.localToGlobal(Offset.zero).dy;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final height = box.size.height == 0 ? 1.0 : box.size.height;
    return top < screenHeight && top + height > 0;
  }

  void _stopWaiting() {
    _visibilityTimer?.cancel();
    _visibilityTimer = null;
    _waitingForVisibility = false;
  }

  NativeTemplateStyle _style() => NativeTemplateStyle(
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
      );

  @override
  void dispose() {
    // The ad is NOT disposed: it stays cached for the next time this
    // slot is built (scroll back, screen re-open).
    _stopWaiting();
    NativeAdManager.instance.detach(_key!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slot = NativeAdManager.instance.slot(_key!);

    return ValueListenableBuilder<NativeState>(
      valueListenable: slot.state,
      builder: (context, state, _) {
        final ad = slot.ad;

        // Waiting for the slot to scroll into view: keep its space with a
        // shimmer so the layout does not jump when the request starts.
        if (_waitingForVisibility) {
          return NativeAdShimmer(
            accent: widget.accent,
            isDark: widget.isDark,
            surface: widget.surface,
            height: 336,
          );
        }

        // Ads disabled or loading failed: remove the entire space.
        if (state == NativeState.failed || state == NativeState.idle) {
          return const SizedBox.shrink();
        }

        // Loading: display shimmer instead of blank space.
        if (state == NativeState.loading || ad == null) {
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
              child: AdWidget(key: ValueKey(ad), ad: ad),
            ),
          ),
        );
      },
    );
  }
}
