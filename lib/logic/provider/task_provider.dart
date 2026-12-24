import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:task_management_app/logic/services/notification_service.dart';
import 'package:task_management_app/logic/services/reminder_sync_plan.dart';

class TaskProvider extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  List<Map<String, dynamic>> _tasks = [];
  String _searchQuery = '';
  bool _isLoading = true;
  StreamSubscription? _taskSubscription;
  bool _cacheLoaded = false;
  bool _receivedTaskSnapshot = false;
  bool _notificationsEnabled = true;
  String? _listeningUid;
  int _listenerGeneration = 0;
  int _notificationGeneration = 0;
  int _taskSnapshotGeneration = 0;
  Future<void> _notificationWork = Future<void>.value();

  bool get isLoading => _isLoading;

  List<Map<String, dynamic>> get tasks {
    if (_searchQuery.isEmpty) return _tasks;
    return _tasks
        .where((task) =>
            task['title'].toLowerCase().contains(_searchQuery.toLowerCase()))
        .toList();
  }

  List<Map<String, dynamic>> _mapDocs(QuerySnapshot snapshot) {
    return snapshot.docs.map((doc) {
      final data = doc.data() as Map<String, dynamic>;
      return {
        'id': doc.id,
        'title': data['title'],
        'isCompleted': data['isCompleted'],
        'reminder': data['reminder'],
      };
    }).toList();
  }

  void listenToTasks({required bool notificationsEnabled}) {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;

    if (_listeningUid != uid) {
      _tasks = [];
      _cacheLoaded = false;
      _receivedTaskSnapshot = false;
      _listeningUid = uid;
      _listenerGeneration++;
    }

    _notificationsEnabled = notificationsEnabled;
    _isLoading = true;
    notifyListeners();
    _taskSubscription?.cancel();
    final listenerGeneration = _listenerGeneration;

    final taskCollection = _firestore
        .collection('users')
        .doc(uid)
        .collection('tasks')
        .orderBy('createdAt', descending: true);

    if (!_cacheLoaded) {
      _cacheLoaded = true;
      taskCollection
          .get(const GetOptions(source: Source.cache))
          .then((snapshot) {
        if (listenerGeneration != _listenerGeneration ||
            _receivedTaskSnapshot) {
          return;
        }
        final cachedTasks = _mapDocs(snapshot);
        _tasks = cachedTasks;
        _isLoading = false;
        notifyListeners();
        _queueNotificationSync(
          tasks: cachedTasks,
          canCancelUnknownNotifications: false,
        );
      }).catchError((Object error, StackTrace stackTrace) {
        _reportError('Loading cached tasks', error, stackTrace);
      });
    }

    _taskSubscription = taskCollection
        .snapshots(includeMetadataChanges: true)
        .listen((snapshot) {
      if (listenerGeneration != _listenerGeneration) return;
      _receivedTaskSnapshot = true;
      final snapshotTasks = _mapDocs(snapshot);
      _tasks = snapshotTasks;
      _isLoading = false;
      notifyListeners();
      _queueNotificationSync(
        tasks: snapshotTasks,
        canCancelUnknownNotifications: !snapshot.metadata.isFromCache &&
            !snapshot.metadata.hasPendingWrites,
      );
    }, onError: (Object error, StackTrace stackTrace) {
      _reportError('Listening to tasks', error, stackTrace);
    });
  }

  void disposeTaskListener() {
    _listenerGeneration++;
    _taskSubscription?.cancel();
    _taskSubscription = null;
    _listeningUid = null;
    _tasks = [];
    _isLoading = false;
    notifyListeners();
  }

  Future<void> stopListeningAndCancelNotifications() async {
    _notificationsEnabled = false;
    _notificationGeneration++;
    _listenerGeneration++;
    await _taskSubscription?.cancel();
    _taskSubscription = null;
    _listeningUid = null;
    _tasks = [];
    _isLoading = false;
    notifyListeners();
    await _notificationWork;
    await NotificationService.cancelAllNotifications();
  }

  void resumeListening({required bool notificationsEnabled}) {
    listenToTasks(notificationsEnabled: notificationsEnabled);
  }

  @override
  void dispose() {
    _listenerGeneration++;
    _taskSubscription?.cancel();
    super.dispose();
  }

  Future<void> refreshTasks() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;

    _isLoading = true;
    notifyListeners();
    final snapshot = await _firestore
        .collection('users')
        .doc(uid)
        .collection('tasks')
        .orderBy('createdAt', descending: true)
        .get(const GetOptions(source: Source.server));

    final serverTasks = _mapDocs(snapshot);
    _tasks = serverTasks;
    _isLoading = false;
    notifyListeners();
    _queueNotificationSync(
      tasks: serverTasks,
      canCancelUnknownNotifications: true,
    );
  }

  Future<void> setNotificationsEnabled(bool enabled) async {
    _notificationsEnabled = enabled;
    if (!enabled) {
      _notificationGeneration++;
      await _notificationWork;
      await NotificationService.cancelAllNotifications();
      return;
    }

    _queueNotificationSync(
      tasks: _tasks,
      canCancelUnknownNotifications: false,
    );
  }

  Future<void> addTask(String title, {DateTime? reminder}) async {
    final uid = _auth.currentUser!.uid;
    final colRef = _firestore.collection('users').doc(uid).collection('tasks');
    final docRef = colRef.doc();

    unawaited(_reportWriteError(
      docRef.set({
        'title': title,
        'isCompleted': false,
        'createdAt': FieldValue.serverTimestamp(),
        'reminder': reminder != null ? Timestamp.fromDate(reminder) : null,
      }),
      'Adding task',
    ));

    if (reminder != null && _notificationsEnabled) {
      await _enqueueNotificationWork(() {
        if (!_notificationsEnabled) return Future<void>.value();
        return NotificationService.scheduleNotification(
            taskId: docRef.id,
            title: 'Task Reminder',
            body: title,
            scheduledTime: reminder);
      });
    }
  }

  Future<void> editTask(String taskId, String newTitle,
      {DateTime? newReminder}) async {
    final uid = _auth.currentUser!.uid;
    final docRef =
        _firestore.collection('users').doc(uid).collection('tasks').doc(taskId);

    unawaited(_reportWriteError(
      docRef.update({
        'title': newTitle,
        'reminder':
            newReminder != null ? Timestamp.fromDate(newReminder) : null,
      }),
      'Editing task',
    ));

    await _enqueueNotificationWork(() async {
      await NotificationService.cancelNotification(taskId);
      final existingTask =
          _tasks.firstWhere((task) => task['id'] == taskId, orElse: () => {});
      final isCompleted = existingTask['isCompleted'] ?? false;
      if (_notificationsEnabled && !isCompleted && newReminder != null) {
        await NotificationService.scheduleNotification(
          taskId: taskId,
          title: 'Task Reminder',
          body: newTitle,
          scheduledTime: newReminder,
        );
      }
    });
  }

  Future<void> deleteTask(String taskId) async {
    final uid = _auth.currentUser!.uid;
    unawaited(_reportWriteError(
      _firestore
          .collection('users')
          .doc(uid)
          .collection('tasks')
          .doc(taskId)
          .delete(),
      'Deleting task',
    ));

    await _enqueueNotificationWork(
      () => NotificationService.cancelNotification(taskId),
    );
  }

  Future<void> deleteAllTasks() async {
    final uid = _auth.currentUser!.uid;
    final batch = _firestore.batch();
    final taskCollection =
        _firestore.collection('users').doc(uid).collection('tasks');
    final taskIds = _tasks.map((task) => task['id'] as String).toList();

    for (final taskId in taskIds) {
      batch.delete(taskCollection.doc(taskId));
    }

    unawaited(_reportWriteError(batch.commit(), 'Deleting all tasks'));
    await _enqueueNotificationWork(() async {
      await Future.wait(
        taskIds.map(NotificationService.cancelNotification),
      );
    });
  }

  Future<void> toggleTaskStatus(String taskId, bool isCompleted) async {
    final uid = _auth.currentUser!.uid;
    final docRef =
        _firestore.collection('users').doc(uid).collection('tasks').doc(taskId);
    unawaited(_reportWriteError(
      docRef.update({'isCompleted': isCompleted}),
      'Updating task status',
    ));

    final task =
        _tasks.firstWhere((task) => task['id'] == taskId, orElse: () => {});
    final reminderTimestamp = task['reminder'];
    final reminder = reminderTimestamp is Timestamp
        ? reminderTimestamp.toDate()
        : reminderTimestamp is DateTime
            ? reminderTimestamp
            : null;

    await _enqueueNotificationWork(() async {
      if (isCompleted || !_notificationsEnabled) {
        await NotificationService.cancelNotification(taskId);
      } else if (reminder != null && reminder.isAfter(DateTime.now())) {
        await NotificationService.scheduleNotification(
          taskId: taskId,
          title: 'Task Reminder',
          body: task['title'],
          scheduledTime: reminder,
        );
      }
    });
  }

  void updateSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void _queueNotificationSync({
    required List<Map<String, dynamic>> tasks,
    required bool canCancelUnknownNotifications,
  }) {
    final notificationGeneration = _notificationGeneration;
    final snapshotGeneration = ++_taskSnapshotGeneration;
    final taskSnapshot = List<Map<String, dynamic>>.unmodifiable(tasks);
    unawaited(_enqueueNotificationWork(() async {
      if (notificationGeneration != _notificationGeneration ||
          snapshotGeneration != _taskSnapshotGeneration) {
        return;
      }
      await _syncPendingNotifications(
        tasks: taskSnapshot,
        canCancelUnknownNotifications: canCancelUnknownNotifications,
        snapshotGeneration: snapshotGeneration,
      );
    }));
  }

  Future<void> _syncPendingNotifications({
    required List<Map<String, dynamic>> tasks,
    required bool canCancelUnknownNotifications,
    required int snapshotGeneration,
  }) async {
    final pending = await NotificationService.pendingNotificationIds();
    if (snapshotGeneration != _taskSnapshotGeneration) return;
    final candidates = <ReminderCandidate>[];
    for (final task in tasks) {
      final reminder = task['reminder'];
      final scheduledTime = reminder is Timestamp
          ? reminder.toDate()
          : reminder is DateTime
              ? reminder
              : null;
      if (scheduledTime == null) continue;
      candidates.add(ReminderCandidate(
        taskId: task['id'] as String,
        title: task['title'] as String,
        scheduledTime: scheduledTime,
        isCompleted: task['isCompleted'] as bool,
      ));
    }

    final plan = createReminderSyncPlan(
      tasks: candidates,
      pendingNotificationIds: pending,
      notificationsEnabled: _notificationsEnabled,
      canCancelUnknownNotifications: canCancelUnknownNotifications,
    );

    for (final notificationId in plan.notificationIdsToCancel) {
      if (snapshotGeneration != _taskSnapshotGeneration) return;
      await NotificationService.cancelNotificationById(notificationId);
    }
    for (final task in plan.toSchedule) {
      if (snapshotGeneration != _taskSnapshotGeneration) return;
      await NotificationService.scheduleNotification(
        taskId: task.taskId,
        title: 'Task Reminder',
        body: task.title,
        scheduledTime: task.scheduledTime,
      );
    }
  }

  Future<void> _enqueueNotificationWork(Future<void> Function() work) {
    final action = _notificationWork.then((_) => work());
    _notificationWork =
        action.catchError((Object error, StackTrace stackTrace) {
      _reportError('Synchronizing notifications', error, stackTrace);
    });
    return _notificationWork;
  }

  Future<void> _reportWriteError(Future<void> write, String operation) async {
    try {
      await write;
    } catch (error, stackTrace) {
      _reportError(operation, error, stackTrace);
    }
  }

  void _reportError(String operation, Object error, StackTrace stackTrace) {
    FlutterError.reportError(FlutterErrorDetails(
      exception: error,
      stack: stackTrace,
      library: 'Task Flow',
      context: ErrorDescription(operation),
    ));
  }
}
