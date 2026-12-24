import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../constants/app_colors.dart';
import '../model/daily_reward.dart';
import '../services/ads/ad_config.dart';
import '../services/ads/rewarded_ad_service.dart';
import '../services/analytics_service.dart';
import '../services/remote_config_service.dart';
import '../storage/game_storage.dart';
import 'app_dialog.dart';

/// Shows today's reward if it has not been taken yet. Completes when the
/// dialog closes.
Future<void> showDailyRewardIfAvailable(BuildContext context) async {
  if (!RemoteConfigService.instance.dailyRewardEnabled) return;

  final day = GameStorage.claimableDailyRewardDay(DateTime.now());
  if (day == null) return;

  await showDialog<void>(
    context: context,
    builder: (_) => _DailyRewardDialog(day: day),
  );
}

class _DailyRewardDialog extends StatefulWidget {
  const _DailyRewardDialog({required this.day});

  final int day;

  @override
  State<_DailyRewardDialog> createState() => _DailyRewardDialogState();
}

class _DailyRewardDialogState extends State<_DailyRewardDialog> {
  bool _busy = false;

  bool get _canDouble => AdConfig.rewardedBonusEnabled;

  RewardedAdService get _ad => RewardedAdService.of(RewardedPlacement.bonus);

  int get _coins => DailyReward.coins[widget.day - 1];

  @override
  void initState() {
    super.initState();
    if (_canDouble) _ad.loadAd();
  }

  Future<void> _claim({required bool doubled}) async {
    final amount = doubled ? _coins * 2 : _coins;
    await GameStorage.claimDailyReward(
      now: DateTime.now(),
      day: widget.day,
      coins: amount,
    );
    AnalyticsService.instance.logEvent(
      'daily_reward_claimed',
      parameters: {
        'day': widget.day,
        'amount': amount,
        'doubled': doubled ? 1 : 0,
      },
    );
    if (mounted) Navigator.of(context).pop();
  }

  void _claimOnce() {
    if (_busy) return;
    setState(() => _busy = true);
    _claim(doubled: false);
  }

  void _claimDouble() {
    if (_busy) return;
    setState(() => _busy = true);

    void unlock() {
      if (mounted) setState(() => _busy = false);
    }

    _ad.showAd(
      onRewardEarned: () => _claim(doubled: true),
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
      icon: Icons.card_giftcard_rounded,
      title: 'daily_reward_title'.tr,
      message: 'daily_reward_come_back'.tr,
      content: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          for (var d = 1; d <= DailyReward.coins.length; d++)
            _DayTile(
              day: d,
              coins: DailyReward.coins[d - 1],
              isToday: d == widget.day,
              isDone: d < widget.day,
            ),
        ],
      ),
      actions: [
        if (_canDouble) ...[
          SizedBox(
            width: double.infinity,
            child: AppDialog.primary(
              icon: Icons.play_circle_fill_rounded,
              label: 'daily_reward_double'.trParams({'count': '${_coins * 2}'}),
              onPressed: _busy ? null : _claimDouble,
            ),
          ),
          const SizedBox(height: 10),
        ],
        SizedBox(
          width: double.infinity,
          child: AppDialog.secondary(
            context: context,
            label: 'daily_reward_claim'.trParams({'count': '$_coins'}),
            onPressed: _busy ? null : _claimOnce,
          ),
        ),
      ],
    );
  }
}

class _DayTile extends StatelessWidget {
  const _DayTile({
    required this.day,
    required this.coins,
    required this.isToday,
    required this.isDone,
  });

  final int day;
  final int coins;
  final bool isToday;
  final bool isDone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      width: 72,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: isToday
            ? AppColors.primary.withValues(alpha: 0.18)
            : scheme.surfaceContainerHighest,
        border: Border.all(
          color: isToday ? AppColors.primary : Colors.transparent,
          width: 2,
        ),
      ),
      child: Column(
        children: [
          Text(
            'daily_reward_day'.trParams({'day': '$day'}),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          Icon(
            isDone ? Icons.check_circle_rounded : Icons.monetization_on_rounded,
            color: isDone ? const Color(0xFF35D68A) : const Color(0xFFFFB34F),
            size: 22,
          ),
          const SizedBox(height: 2),
          Text('$coins', style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}
