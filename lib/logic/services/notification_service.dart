// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task_management_app/presentation/widgets/dialog/custom_confirmation_dialogbox.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tzdata;

class NotificationService {
  static final _notificationsPlugin = FlutterLocalNotificationsPlugin();
  static const _restrictedDeviceChannel =
      MethodChannel('task_flow/restricted_device');
  static const _restrictedDeviceReminderShownKey =
      'restricted_device_reminder_shown';

  // Initialize plugin
  static Future<void> init() async {
    // Timezone setup
    tzdata.initializeTimeZones();

    // Android setup
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');

    // iOS setup
    const iosInit = DarwinInitializationSettings();

    const settings = InitializationSettings(android: androidInit, iOS: iosInit);

    await _notificationsPlugin.initialize(settings);
  }

  // Check and request notification permission
  static Future<bool> checkAndRequestPermission(BuildContext context) async {
    final status = await Permission.notification.status;

    if (status.isGranted) return true;

    if (status.isDenied || status.isRestricted) {
      final result = await Permission.notification.request();
      if (result.isGranted) return true;
    }

    if (status.isPermanentlyDenied || status.isDenied) {
      await showDialog(
        context: context,
        animationStyle: AnimationStyle(
          curve: Curves.easeInQuart,
          duration: const Duration(milliseconds: 300),
          reverseDuration: const Duration(milliseconds: 200),
        ),
        builder: (context) => CustomConfirmationDialogbox(
          onPressed: () async {
            Navigator.pop(context);
            await openAppSettings();
          },
          title: "Notifications Disabled",
          contentText:
              "You've denied notification permissions. To receive task reminders, please enable notifications from app settings.",
          buttonText: "Open Settings",
        ),
      );
    }

    return false;
  }

  static Future<void> requestExactAlarmPermission() async {
    final androidPlugin =
        _notificationsPlugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin == null) return;

    try {
      final canScheduleExact =
          await androidPlugin.canScheduleExactNotifications();
      if (canScheduleExact != true) {
        await androidPlugin.requestExactAlarmsPermission();
      }
    } on PlatformException {
      // Scheduling will use the inexact mode when exact access is unavailable.
    }
  }

  static Future<void> showRestrictedDeviceReminder(BuildContext context) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;

    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_restrictedDeviceReminderShownKey) ?? false) return;
    final isRestrictedManufacturer = await _restrictedDeviceChannel
        .invokeMethod<bool>('isRestrictedManufacturer');
    if (isRestrictedManufacturer != true) return;

    if (!context.mounted) return;
    await prefs.setBool(_restrictedDeviceReminderShownKey, true);

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Keep Task Flow reminders working'),
        content: const Text(
          'On Tecno, Infinix, and itel phones, allow Task Flow under '
          'App management > App launch so reminders can run in the background.',
        ),
        actions: [
          TextButton(
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              await openAppSettings();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  // Schedule notification for a specific time
  static Future<void> scheduleNotification({
    required String taskId,
    required String title,
    required String body,
    required DateTime scheduledTime,
  }) async {
    final scheduleDate = tz.TZDateTime.from(scheduledTime, tz.local);

    // Skip notification if the reminder is in the past
    if (scheduleDate.isBefore(tz.TZDateTime.now(tz.local))) {
      return;
    }

    final androidDetails = AndroidNotificationDetails(
      'reminder_channel',
      'Reminders',
      channelDescription: 'Task Reminder Notifications',
      importance: Importance.max,
      priority: Priority.high,
      enableVibration: true,
      playSound: true,
    );

    final notificationDetails = NotificationDetails(android: androidDetails);

    final androidPlugin =
        _notificationsPlugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    var scheduleMode = AndroidScheduleMode.inexactAllowWhileIdle;
    if (androidPlugin != null) {
      try {
        if (await androidPlugin.canScheduleExactNotifications() == true) {
          scheduleMode = AndroidScheduleMode.exactAllowWhileIdle;
        }
      } on PlatformException {
        scheduleMode = AndroidScheduleMode.inexactAllowWhileIdle;
      }
    }

    try {
      await _schedule(
        taskId.hashCode,
        title,
        body,
        scheduleDate,
        notificationDetails,
        scheduleMode,
      );
    } on PlatformException {
      if (scheduleMode != AndroidScheduleMode.exactAllowWhileIdle) rethrow;
      await _schedule(
        taskId.hashCode,
        title,
        body,
        scheduleDate,
        notificationDetails,
        AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  static Future<void> _schedule(
    int notificationId,
    String title,
    String body,
    tz.TZDateTime scheduleDate,
    NotificationDetails details,
    AndroidScheduleMode scheduleMode,
  ) {
    return _notificationsPlugin.zonedSchedule(
      notificationId,
      title,
      body,
      scheduleDate,
      details,
      androidScheduleMode: scheduleMode,
    );
  }

  // Cancel Notifications
  static Future<void> cancelNotification(String taskId) async {
    await _notificationsPlugin.cancel(taskId.hashCode);
  }

  static Future<void> cancelNotificationById(int notificationId) async {
    await _notificationsPlugin.cancel(notificationId);
  }

  static Future<Set<int>> pendingNotificationIds() async {
    final requests = await _notificationsPlugin.pendingNotificationRequests();
    return requests.map((request) => request.id).toSet();
  }

  static Future<void> cancelAllNotifications() async {
    await _notificationsPlugin.cancelAll();
  }
}
