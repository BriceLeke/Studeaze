import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../models/app_models.dart';

/// Repository for all StudyTask and RevisionTask operations via Firestore.
/// Data is scoped under users/{userId}/study_tasks and users/{userId}/revision_tasks.
class ScheduleRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final _uuid = const Uuid();

  CollectionReference _studyTasks(String userId) =>
      _db.collection('users').doc(userId).collection('study_tasks');

  CollectionReference _revisionTasks(String userId) =>
      _db.collection('users').doc(userId).collection('revision_tasks');

  // ─── Study Tasks ──────────────────────────────────────────────────────────

  Future<List<StudyTask>> getTasksForDate(String userId, DateTime date) async {
    final dateStr = date.toIso8601String().split('T')[0];
    final snapshot = await _studyTasks(userId)
        .where('scheduledDate', isGreaterThanOrEqualTo: dateStr) // approximate search
        .get();
    
    // Filter more precisely in memory or use proper date range queries
    return snapshot.docs
        .map((doc) => StudyTask.fromMap(doc.data() as Map<String, dynamic>))
        .where((task) => _isSameDay(task.scheduledDate, date))
        .toList();
  }

  bool _isSameDay(DateTime d1, DateTime d2) =>
      d1.year == d2.year && d1.month == d2.month && d1.day == d2.day;

  Future<List<StudyTask>> getAllTasks(String userId) async {
    final snapshot = await _studyTasks(userId).get();
    return snapshot.docs
        .map((doc) => StudyTask.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }

  Future<List<StudyTask>> getOverdueTasks(String userId) async {
    final now = DateTime.now();
    final todayStr = now.toIso8601String().split('T')[0];
    final snapshot = await _studyTasks(userId)
        .where('isCompleted', isEqualTo: false)
        .where('scheduledDate', isLessThan: todayStr)
        .orderBy('scheduledDate', descending: false)
        .get();
    
    return snapshot.docs
        .map((doc) => StudyTask.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }

  Future<void> addTask(StudyTask task) =>
      _studyTasks(task.userId).doc(task.id).set(task.toMap());

  Future<void> addTasks(List<StudyTask> tasks) async {
    final batch = _db.batch();
    for (final task in tasks) {
      batch.set(_studyTasks(task.userId).doc(task.id), task.toMap());
    }
    await batch.commit();
  }

  Future<void> updateTask(StudyTask task) =>
      _studyTasks(task.userId).doc(task.id).update(task.toMap());

  Future<void> deleteTask(String userId, String taskId) =>
      _studyTasks(userId).doc(taskId).delete();

  Future<void> deleteAllTasksForUser(String userId) async {
    final snapshot = await _studyTasks(userId).get();
    final batch = _db.batch();
    for (final doc in snapshot.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  // ─── Revision Tasks ───────────────────────────────────────────────────────

  Future<List<RevisionTask>> getRevisionTasks(String userId) async {
    final snapshot = await _revisionTasks(userId).get();
    return snapshot.docs
        .map((doc) => RevisionTask.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }

  Future<List<RevisionTask>> getPendingRevisions(String userId) async {
    final snapshot = await _revisionTasks(userId)
        .where('isCompleted', isEqualTo: false)
        .get();
    return snapshot.docs
        .map((doc) => RevisionTask.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }

  Future<void> addRevisionTask(RevisionTask task) =>
      _revisionTasks(task.userId).doc(task.id).set(task.toMap());

  Future<void> updateRevisionTask(RevisionTask task) =>
      _revisionTasks(task.userId).doc(task.id).update(task.toMap());

  // ─── Study Streak ─────────────────────────────────────────────────────────

  Future<int> computeStreak(String userId) async {
    final tasks = await getAllTasks(userId);
    final completedDays = tasks
        .where((t) => t.isCompleted && t.completedAt != null)
        .map((t) => _dateOnly(t.completedAt!))
        .toSet()
        .toList()
      ..sort((a, b) => b.compareTo(a));

    int streak = 0;
    DateTime check = _dateOnly(DateTime.now());
    for (final day in completedDays) {
      if (day == check || day == check.subtract(const Duration(days: 1))) {
        streak++;
        check = day.subtract(const Duration(days: 1));
      } else {
        break;
      }
    }
    return streak;
  }

  DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  // ─── Auto-Rebalancer ──────────────────────────────────────────────────────

  Future<List<StudyTask>> rebalanceMissedTasks({
    required String userId,
    required List<StudyTask> overdueTasks,
    int spreadDays = 2,
  }) async {
    final rescheduled = <StudyTask>[];
    final now = DateTime.now();

    final batch = _db.batch();

    for (int i = 0; i < overdueTasks.length; i++) {
      final original = overdueTasks[i];
      final targetDay = i % spreadDays + 1;
      final newDate = DateTime(now.year, now.month, now.day + targetDay,
          original.scheduledDate.hour, original.scheduledDate.minute);

      final newTask = StudyTask(
        id: _uuid.v4(),
        userId: userId,
        topicId: original.topicId,
        scheduledDate: newDate,
        durationMinutes: original.durationMinutes,
        isRevision: original.isRevision,
      );

      // Mark the original as "dismissed"
      batch.update(_studyTasks(userId).doc(original.id), 
        original.copyWith(isCompleted: true, completedAt: now).toMap());
      
      // Add the new task
      batch.set(_studyTasks(userId).doc(newTask.id), newTask.toMap());
      rescheduled.add(newTask);
    }

    await batch.commit();
    return rescheduled;
  }

  /// Gets the timestamp of the most recent study session for a user.
  Future<DateTime?> getLastSession(String userId) async {
    final snapshot = await _db.collection('users')
        .doc(userId)
        .collection('sessions')
        .orderBy('startedAt', descending: true)
        .limit(1)
        .get();
    
    if (snapshot.docs.isEmpty) return null;
    final data = snapshot.docs.first.data();
    return DateTime.parse(data['startedAt']);
  }
}
