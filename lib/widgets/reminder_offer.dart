import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../services/analytics_service.dart';
import '../services/notification_service.dart';
import '../services/remote_config_service.dart';
import '../storage/game_storage.dart';
import 'app_dialog.dart';

/// Offers the daily reminder, once. [source] tells analytics where from.
Future<void> offerReminder(
  BuildContext context, {
  required String source,
}) async {
  if (!RemoteConfigService.instance.dailyPuzzleEnabled ||
      GameStorage.isReminderAsked() ||
      GameStorage.isReminderEnabled()) {
    return;
  }
  await GameStorage.setReminderAsked();
  if (!context.mounted) return;

  final analytics = AnalyticsService.instance;
  analytics.logEvent('reminder_offer_shown', parameters: {'source': source});

  final accepted = await showDialog<bool>(
    context: context,
    builder: (context) => AppDialog(
      icon: Icons.notifications_active_rounded,
      title: 'reminder_ask_title'.tr,
      message: 'reminder_ask_text'.tr,
      actions: [
        Row(
          children: [
            Expanded(
              child: AppDialog.secondary(
                context: context,
                label: 'reminder_later'.tr,
                onPressed: () => Navigator.pop(context, false),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: AppDialog.primary(
                label: 'reminder_turn_on'.tr,
                onPressed: () => Navigator.pop(context, true),
              ),
            ),
          ],
        ),
      ],
    ),
  );

  final granted =
      accepted == true && await NotificationService.instance.enable();
  analytics.logEvent(
    granted ? 'reminder_enabled' : 'reminder_declined',
    parameters: {'source': source},
  );
}
