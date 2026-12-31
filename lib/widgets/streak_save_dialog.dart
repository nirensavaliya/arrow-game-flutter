import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../model/daily_reward.dart';
import '../services/ads/ad_config.dart';
import '../services/ads/rewarded_ad_service.dart';
import '../services/analytics_service.dart';
import '../services/notification_service.dart';
import '../services/remote_config_service.dart';
import '../storage/game_storage.dart';
import 'app_dialog.dart';

/// Offers to keep a streak that missed yesterday, for a rewarded ad.
/// Completes when the dialog closes.
Future<void> showStreakSaveIfAvailable(BuildContext context) async {
  if (!RemoteConfigService.instance.streakSaveEnabled ||
      !AdConfig.rewardedEnabled) {
    return;
  }

  final today = DailyReward.dayNumber(DateTime.now());
  final days = GameStorage.savableStreak(today);
  if (days == 0) return;

  AnalyticsService.instance.logEvent(
    'streak_save_offered',
    parameters: {'days': days},
  );
  await showDialog<void>(
    context: context,
    builder: (_) => _StreakSaveDialog(days: days, today: today),
  );
}

class _StreakSaveDialog extends StatefulWidget {
  const _StreakSaveDialog({required this.days, required this.today});

  final int days;
  final int today;

  @override
  State<_StreakSaveDialog> createState() => _StreakSaveDialogState();
}

class _StreakSaveDialogState extends State<_StreakSaveDialog> {
  bool _busy = false;

  RewardedAdService get _ad => RewardedAdService.of(RewardedPlacement.bonus);

  @override
  void initState() {
    super.initState();
    _ad.loadAd();
  }

  Future<void> _save() async {
    await GameStorage.saveStreak(widget.today);
    AnalyticsService.instance.logEvent(
      'streak_saved',
      parameters: {'days': widget.days},
    );
    // Today's reminder mentions the streak again.
    NotificationService.instance.refresh();
    if (mounted) Navigator.of(context).pop();
  }

  void _watch() {
    if (_busy) return;
    setState(() => _busy = true);

    void unlock() {
      if (mounted) setState(() => _busy = false);
    }

    _ad.showAd(
      onRewardEarned: _save,
      onClosedWithoutReward: unlock,
      onUnavailable: () {
        unlock();
        Get.snackbar(
          'ad_not_ready'.tr,
          'ad_not_ready_message'.tr,
          snackPosition: SnackPosition.TOP,
          duration: const Duration(seconds: 3),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      icon: Icons.local_fire_department_rounded,
      color: const Color(0xFFFF7A00),
      title: 'streak_save_title'.trParams({'count': '${widget.days}'}),
      message: 'streak_save_text'.tr,
      actions: [
        SizedBox(
          width: double.infinity,
          child: AppDialog.primary(
            icon: Icons.play_circle_fill_rounded,
            label: 'streak_save_button'.tr,
            onPressed: _busy ? null : _watch,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: AppDialog.secondary(
            context: context,
            label: 'update_later'.tr,
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
          ),
        ),
      ],
    );
  }
}
