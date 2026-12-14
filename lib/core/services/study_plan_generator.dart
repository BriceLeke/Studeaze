import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../models/app_models.dart';

/// Generates and manages the personalized study plan using Firestore.
class StudyPlanGenerator {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final _uuid = const Uuid();

  /// SM-2 spaced repetition intervals in days
  static const List<int> sm2Intervals = [1, 3, 7, 14, 30];

  CollectionReference _studyTasks(String userId) =>
      _db.collection('users').doc(userId).collection('study_tasks');

  // Flat topics collection — same path as SubjectRepository._topics()
  CollectionReference _topics(String userId) =>
      _db.collection('users').doc(userId).collection('topics');

  CollectionReference _revisionTasks(String userId) =>
      _db.collection('users').doc(userId).collection('revision_tasks');

  /// Generates a complete study plan for a user, deleting the existing one first.
  Future<void> generatePlan(AppUser user) async {
    if (user.examDate == null) return;

    final today = DateTime.now();
    final examDate = user.examDate!;
    final totalDays = examDate.difference(today).inDays;
    if (totalDays <= 0) return;

    // 1. Clear old study tasks in Firestore-safe batches (max 500 ops/batch)
    final existingTasks = await _studyTasks(user.id).get();
    const batchSize = 400;
    for (int i = 0; i < existingTasks.docs.length; i += batchSize) {
      final deleteBatch = _db.batch();
      for (final doc in existingTasks.docs.skip(i).take(batchSize)) {
        deleteBatch.delete(doc.reference);
      }
      await deleteBatch.commit();
    }

    // 2. Load all incomplete topics for this user from the flat topics collection
    final topicSnap = await _topics(user.id)
        .where('status', isNotEqualTo: TopicStatus.completed.name)
        .get();

    final Map<String, List<Topic>> subjectTopics = {};
    for (final doc in topicSnap.docs) {
      final topic = Topic.fromMap(doc.data() as Map<String, dynamic>);
      subjectTopics.putIfAbsent(topic.subjectId, () => []).add(topic);
    }

    if (subjectTopics.isEmpty) return;

    // 3. Calculate daily capacity and build study tasks
    final dailyMinutes = (user.dailyStudyHours * 60).toInt().clamp(15, 720);
    final queue = interleaveTopics(subjectTopics);
    final tasks = buildPlanTasks(
      userId: user.id,
      queue: queue,
      startDate: today,
      totalDays: totalDays,
      dailyMinutes: dailyMinutes,
      generateId: _uuid.v4,
    );

    // 4. Write all tasks to Firestore in batches (max 500 per batch)
    for (int i = 0; i < tasks.length; i += batchSize) {
      final batch = _db.batch();
      for (final task in tasks.skip(i).take(batchSize)) {
        batch.set(_studyTasks(user.id).doc(task.id), task.toMap());
      }
      await batch.commit();
    }
  }

  /// Distributes [queue] across up to [totalDays] days without skipping or
  /// stalling on topics whose duration exceeds [dailyMinutes].
  static List<StudyTask> buildPlanTasks({
    required String userId,
    required List<Topic> queue,
    required DateTime startDate,
    required int totalDays,
    required int dailyMinutes,
    required String Function() generateId,
  }) {
    if (queue.isEmpty || totalDays <= 0 || dailyMinutes <= 0) return [];

    final List<StudyTask> tasks = [];
    int dayOffset = 0;
    int minutesUsedToday = 0;

    for (final topic in queue) {
      int remaining = topic.estimatedMinutes > 0 ? topic.estimatedMinutes : 30;

      while (remaining > 0 && dayOffset < totalDays) {
        final availableToday = dailyMinutes - minutesUsedToday;
        if (availableToday <= 0) {
          dayOffset++;
          minutesUsedToday = 0;
          continue;
        }

        // If the topic fits today OR the topic is bigger than an entire day,
        // allocate as much as fits today (splitting across days if needed).
        if (remaining <= availableToday || remaining > dailyMinutes) {
          final alloc = remaining <= availableToday ? remaining : availableToday;
          tasks.add(StudyTask(
            id: generateId(),
            userId: userId,
            topicId: topic.id,
            scheduledDate: startDate.add(Duration(days: dayOffset)),
            durationMinutes: alloc,
            isRevision: false,
          ));
          remaining -= alloc;
          minutesUsedToday += alloc;
          if (minutesUsedToday >= dailyMinutes) {
            dayOffset++;
            minutesUsedToday = 0;
          }
        } else {
          // Topic fits in a single full day, so defer to tomorrow cleanly.
          dayOffset++;
          minutesUsedToday = 0;
        }
      }
    }

    return tasks;
  }

  /// Interleaves topics across subjects (round-robin) for variety.
  static List<Topic> interleaveTopics(Map<String, List<Topic>> subjectTopics) {
    final result = <Topic>[];
    final lists = subjectTopics.values.where((l) => l.isNotEmpty).toList();
    final maxLen = lists.fold(0, (m, l) => l.length > m ? l.length : m);
    for (int i = 0; i < maxLen; i++) {
      for (final list in lists) {
        if (i < list.length) result.add(list[i]);
      }
    }
    return result;
  }

  /// Schedules SM-2 spaced revision tasks for a completed topic via Firestore.
  Future<void> scheduleRevisions(Topic topic, String userId) async {
    final now = DateTime.now();
    final batch = _db.batch();
    for (int i = 0; i < sm2Intervals.length; i++) {
      final revTask = RevisionTask(
        id: _uuid.v4(),
        topicId: topic.id,
        userId: userId,
        scheduledDate: now.add(Duration(days: sm2Intervals[i])),
        revisionRound: i + 1,
      );
      batch.set(_revisionTasks(userId).doc(revTask.id), revTask.toMap());
    }
    await batch.commit();
  }
}
