import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../models/app_models.dart';
import '../repositories/schedule_repository.dart';
import '../services/notification_service.dart';
import '../services/offline_queue_service.dart';
import '../di/service_locator.dart';

/// Manages study tasks, revision tasks, and the study streak.
/// Replaces the scheduling-related portions of the old StudyProvider.
class ScheduleProvider extends ChangeNotifier {
  final ScheduleRepository _repo = ScheduleRepository();
  final _uuid = const Uuid();
  late final NotificationService _notifService = getIt<NotificationService>();

  List<StudyTask> _todayTasks = [];
  List<StudyTask> _allTasks = [];
  List<RevisionTask> _revisionTasks = [];
  List<StudyTask> _overdueTasks = [];
  int _studyStreak = 0;

  String? _currentUserId;
  bool _rebalancerPrompted = false;

  List<StudyTask> get todayTasks => _todayTasks;
  List<StudyTask> get allTasks => _allTasks;
  List<RevisionTask> get revisionTasks => _revisionTasks;
  List<StudyTask> get overdueTasks => _overdueTasks;
  int get studyStreak => _studyStreak;

  // ─── Lazy Loading ──────────────────────────────────────────────────────────

  /// Load today's tasks and check for overdue. Called on home screen init.
  Future<void> loadForToday(String userId) async {
    _currentUserId = userId;
    try {
      _todayTasks = await _repo.getTasksForDate(userId, DateTime.now());
      _overdueTasks = await _repo.getOverdueTasks(userId);
      _studyStreak = await _repo.computeStreak(userId);
      _notifService.rescheduleAllStudyReminders(_todayTasks); // Schedule today's nudges
    } catch (e) {
      debugPrint('ScheduleProvider error: $e');
      _todayTasks = [];
      _overdueTasks = [];
    }
    notifyListeners();
  }

  /// Load all tasks — called when Plan screen opens.
  Future<void> loadAllTasks(String userId) async {
    _currentUserId = userId;
    try {
      _allTasks = await _repo.getAllTasks(userId);
      _revisionTasks = await _repo.getRevisionTasks(userId);
      _notifService.rescheduleAllStudyReminders(_allTasks); // Schedule weekly nudges
    } catch (e) {
      debugPrint('ScheduleProvider error (loadAllTasks): $e');
      _allTasks = [];
      _revisionTasks = [];
    }
    notifyListeners();
  }

  // ─── Auto-Rebalancer ──────────────────────────────────────────────────────

  /// Returns true if there are missed tasks from past days and user hasn't been prompted this session.
  bool get hasOverdueTasks => _overdueTasks.isNotEmpty && !_rebalancerPrompted;

  void markRebalancerPrompted() {
    _rebalancerPrompted = true;
  }

  Future<void> rebalance({int spreadDays = 2}) async {
    if (_currentUserId == null || _overdueTasks.isEmpty) return;
    final rescheduled = await _repo.rebalanceMissedTasks(
      userId: _currentUserId!,
      overdueTasks: _overdueTasks,
      spreadDays: spreadDays,
    );
    _overdueTasks.clear();
    _allTasks.addAll(rescheduled);
    _todayTasks = await _repo.getTasksForDate(_currentUserId!, DateTime.now());
    notifyListeners();
  }

  // ─── CRUD ──────────────────────────────────────────────────────────────────

  Future<StudyTask> addTask({
    required String userId,
    required String topicId,
    required DateTime scheduledDate,
    required int durationMinutes,
    bool isRevision = false,
  }) async {
    final task = StudyTask(
      id: _uuid.v4(),
      userId: userId,
      topicId: topicId,
      scheduledDate: scheduledDate,
      durationMinutes: durationMinutes,
      isRevision: isRevision,
    );
    await _repo.addTask(task);
    _allTasks.add(task);
    // Refresh today list if it's for today
    if (_dateOnly(scheduledDate) == _dateOnly(DateTime.now())) {
      _todayTasks.add(task);
    }
    notifyListeners();
    return task;
  }

  Future<void> completeTask(StudyTask task) async {
    final updated = task.copyWith(isCompleted: true, completedAt: DateTime.now());
    try {
      await _repo.updateTask(updated);
    } catch (e) {
      debugPrint('[ScheduleProvider] completeTask failed, queueing: $e');
      getIt<OfflineQueueService>().queueAction(QueueActionType.completeTask, updated.toMap());
    }
    _updateInList(_allTasks, updated);
    _updateInList(_todayTasks, updated);
    _studyStreak = await _repo.computeStreak(task.userId);
    notifyListeners();
  }

  Future<void> deleteTask(StudyTask task) async {
    if (_currentUserId == null) return;
    await _repo.deleteTask(_currentUserId!, task.id);
    _allTasks.removeWhere((t) => t.id == task.id);
    _todayTasks.removeWhere((t) => t.id == task.id);
    notifyListeners();
  }

  Future<void> addRevisionTask(RevisionTask task) async {
    await _repo.addRevisionTask(task);
    _revisionTasks.add(task);
    notifyListeners();
  }

  Future<void> completeRevisionTask(RevisionTask task) async {
    final updated = RevisionTask(
      id: task.id,
      topicId: task.topicId,
      userId: task.userId,
      scheduledDate: task.scheduledDate,
      isCompleted: true,
      revisionRound: task.revisionRound,
    );
    try {
      await _repo.updateRevisionTask(updated);
    } catch (e) {
      debugPrint('[ScheduleProvider] completeRevisionTask failed, queueing: $e');
      getIt<OfflineQueueService>().queueAction(QueueActionType.completeRevisionTask, updated.toMap());
    }
    _updateInRevisionList(_revisionTasks, updated);
    notifyListeners();
  }

  void _updateInList(List<StudyTask> list, StudyTask updated) {
    final idx = list.indexWhere((t) => t.id == updated.id);
    if (idx != -1) list[idx] = updated;
  }

  void _updateInRevisionList(List<RevisionTask> list, RevisionTask updated) {
    final idx = list.indexWhere((t) => t.id == updated.id);
    if (idx != -1) list[idx] = updated;
  }

  DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  void clear() {
    _todayTasks = [];
    _allTasks = [];
    _revisionTasks = [];
    _overdueTasks = [];
    _studyStreak = 0;
    _currentUserId = null;
    _rebalancerPrompted = false;
    notifyListeners();
  }
}
