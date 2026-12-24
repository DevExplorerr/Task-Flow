import 'package:flutter_test/flutter_test.dart';
import 'package:task_management_app/logic/services/reminder_sync_plan.dart';

void main() {
  group('createReminderSyncPlan', () {
    final now = DateTime(2026, 12, 24, 12);

    test('schedules only future incomplete reminders', () {
      final plan = createReminderSyncPlan(
        tasks: [
          ReminderCandidate(
            taskId: 'future',
            title: 'Future',
            scheduledTime: now.add(const Duration(hours: 1)),
            isCompleted: false,
          ),
          ReminderCandidate(
            taskId: 'completed',
            title: 'Completed',
            scheduledTime: now.add(const Duration(hours: 2)),
            isCompleted: true,
          ),
          ReminderCandidate(
            taskId: 'past',
            title: 'Past',
            scheduledTime: now.subtract(const Duration(minutes: 1)),
            isCompleted: false,
          ),
        ],
        pendingNotificationIds: {},
        notificationsEnabled: true,
        canCancelUnknownNotifications: true,
        now: now,
      );

      expect(plan.toSchedule.map((task) => task.taskId), ['future']);
      expect(plan.notificationIdsToCancel, isEmpty);
    });

    test('does not cancel unknown notifications for incomplete snapshots', () {
      final plan = createReminderSyncPlan(
        tasks: const [],
        pendingNotificationIds: {1, 2},
        notificationsEnabled: true,
        canCancelUnknownNotifications: false,
        now: now,
      );

      expect(plan.toSchedule, isEmpty);
      expect(plan.notificationIdsToCancel, isEmpty);
    });

    test('disabled notifications cancel all pending requests', () {
      final plan = createReminderSyncPlan(
        tasks: [
          ReminderCandidate(
            taskId: 'future',
            title: 'Future',
            scheduledTime: now.add(const Duration(hours: 1)),
            isCompleted: false,
          ),
        ],
        pendingNotificationIds: {1, 2},
        notificationsEnabled: false,
        canCancelUnknownNotifications: false,
        now: now,
      );

      expect(plan.toSchedule, isEmpty);
      expect(plan.notificationIdsToCancel, {1, 2});
    });
  });
}
