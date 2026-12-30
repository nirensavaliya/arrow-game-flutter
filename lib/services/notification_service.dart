import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:timezone/timezone.dart' as tz;

import '../model/daily_reminder.dart';
import '../model/daily_reward.dart';
import '../storage/game_storage.dart';
import 'analytics_service.dart';
import 'ads/app_open_ad_service.dart';
import 'remote_config_service.dart';

/// The daily puzzle reminder. Scheduled on the phone itself, no server.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const int _firstId = 100;

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  Future<void> _queue = Future.value();

  Future<void> _init() async {
    if (_ready) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (_) => _logOpened(),
    );
    _ready = true;

    // Tapped while the app was closed.
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) _logOpened();
  }

  void _logOpened() => AnalyticsService.instance.logEvent('reminder_opened');

  /// Asks the system for permission and, if given, turns the reminder on.
  Future<bool> enable() async {
    // The permission sheet pauses the app; no App Open ad when it closes.
    AppOpenAdService.instance.suppress = true;
    var granted = false;
    try {
      await _init();
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android != null) {
        await android.requestNotificationsPermission();
        granted = await android.areNotificationsEnabled() ?? false;
      } else {
        final ios = _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >();
        granted =
            await ios?.requestPermissions(alert: true, sound: true) ?? false;
      }
    } catch (e) {
      debugPrint('Notification permission error: $e');
    } finally {
      AppOpenAdService.instance.releaseSuppress();
    }

    await GameStorage.setReminderEnabled(granted);
    await refresh();
    return granted;
  }

  /// The reminder is on by default: asks for the system permission on the
  /// first visit to the home screen. Never overrides an earlier choice.
  Future<void> enableByDefault() async {
    if (!RemoteConfigService.instance.dailyPuzzleEnabled ||
        GameStorage.isReminderChosen()) {
      return;
    }
    final granted = await enable();
    AnalyticsService.instance.logEvent(
      granted ? 'reminder_enabled' : 'reminder_declined',
      parameters: {'source': 'first_launch'},
    );
  }

  Future<void> disable() async {
    await GameStorage.setReminderEnabled(false);
    await refresh();
  }

  /// Books the coming reminders again, so they match the current language and
  /// skip today once today's puzzle is solved.
  ///
  /// Calls run one after another, so two cannot mix their bookings.
  Future<void> refresh() => _queue = _queue.then((_) => _refresh());

  Future<void> _refresh() async {
    try {
      await _init();
      for (var i = 0; i < DailyReminder.days; i++) {
        await _plugin.cancel(id: _firstId + i);
      }

      await AnalyticsService.instance.setUserProperty(
        name: 'daily_reminder',
        value: GameStorage.isReminderEnabled() ? 'on' : 'off',
      );

      if (!GameStorage.isReminderEnabled() ||
          !RemoteConfigService.instance.dailyPuzzleEnabled) {
        return;
      }

      final now = DateTime.now();
      final times = DailyReminder.times(
        now,
        solvedToday: GameStorage.isDailyPuzzleSolved(DailyReward.dayNumber(now)),
      );

      final lastPlay = GameStorage.lastPlayDay();
      final streak = GameStorage.currentStreak(DailyReward.dayNumber(now));

      for (var i = 0; i < times.length; i++) {
        // Only on the evening the streak would be lost.
        final atRisk =
            streak >= 2 &&
            lastPlay != null &&
            DailyReward.dayNumber(times[i]) == lastPlay + 1;

        await _plugin.zonedSchedule(
          id: _firstId + i,
          // A single point in time, so the zone it is written in is free.
          scheduledDate: tz.TZDateTime.from(times[i], tz.UTC),
          title: atRisk
              ? 'reminder_streak_title'.trParams({'count': '$streak'})
              : 'reminder_notification_title'.tr,
          body: atRisk
              ? 'reminder_streak_body'.tr
              : 'reminder_notification_body'.tr,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              'daily_puzzle',
              'daily_puzzle'.tr,
              icon: 'ic_notification',
            ),
            iOS: const DarwinNotificationDetails(),
          ),
          // Inexact: needs no exact alarm permission.
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (e) {
      debugPrint('Reminder scheduling error: $e');
    }
  }
}
