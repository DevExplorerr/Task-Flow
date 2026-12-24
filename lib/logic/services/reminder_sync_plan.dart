class ReminderCandidate {
  const ReminderCandidate({
    required this.taskId,
    required this.title,
    required this.scheduledTime,
    required this.isCompleted,
  });

  final String taskId;
  final String title;
  final DateTime scheduledTime;
  final bool isCompleted;

  int get notificationId => taskId.hashCode;
}

class ReminderSyncPlan {
  const ReminderSyncPlan({
    required this.toSchedule,
    required this.notificationIdsToCancel,
  });

  final List<ReminderCandidate> toSchedule;
  final Set<int> notificationIdsToCancel;
}

ReminderSyncPlan createReminderSyncPlan({
  required Iterable<ReminderCandidate> tasks,
  required Set<int> pendingNotificationIds,
  required bool notificationsEnabled,
  required bool canCancelUnknownNotifications,
  DateTime? now,
}) {
  if (!notificationsEnabled) {
    return ReminderSyncPlan(
      toSchedule: const [],
      notificationIdsToCancel: pendingNotificationIds,
    );
  }

  final currentTime = now ?? DateTime.now();
  final toSchedule = tasks
      .where((task) =>
          !task.isCompleted && task.scheduledTime.isAfter(currentTime))
      .toList();
  final currentNotificationIds =
      toSchedule.map((task) => task.notificationId).toSet();

  return ReminderSyncPlan(
    toSchedule: toSchedule,
    notificationIdsToCancel: canCancelUnknownNotifications
        ? pendingNotificationIds.difference(currentNotificationIds)
        : const {},
  );
}
