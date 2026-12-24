import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../model/daily_reward.dart';
import '../services/force_update_service.dart';
import '../storage/game_storage.dart';
import 'app_dialog.dart';

/// Tells the player a newer version is out. They may update or keep playing.
/// Shown at most once a day.
Future<void> showOptionalUpdateIfAvailable(BuildContext context) async {
  final latest = await ForceUpdateService.instance.optionalUpdateVersion();
  if (latest == null || !context.mounted) return;

  final stamp = '$latest|${DailyReward.dayNumber(DateTime.now())}';
  if (GameStorage.lastUpdateOffer() == stamp) return;
  await GameStorage.setLastUpdateOffer(stamp);
  if (!context.mounted) return;

  final update = await showDialog<bool>(
    context: context,
    builder: (context) => AppDialog(
      icon: Icons.system_update_rounded,
      title: 'update_title'.tr,
      message: 'update_text'.tr,
      actions: [
        Row(
          children: [
            Expanded(
              child: AppDialog.secondary(
                context: context,
                label: 'update_later'.tr,
                onPressed: () => Navigator.pop(context, false),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: AppDialog.primary(
                label: 'update_now'.tr,
                onPressed: () => Navigator.pop(context, true),
              ),
            ),
          ],
        ),
      ],
    ),
  );

  if (update == true) await ForceUpdateService.instance.openStore();
}
