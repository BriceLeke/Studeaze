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

    // 1. Clear old study tasks using batch
    final existingTasks = await _studyTasks(user.id).get();
    WriteBatch deleteBatch = _db.batch();
    for (final doc in existingTasks.docs) {
      deleteBatch.delete(doc.reference);
    }
    await deleteBatch.commit();

    // 2. Load all incompleted topics for this user from the flat topics collection
    final topicSnap = await _topics(user.id)
        .where('status', isNotEqualTo: TopicStatus.completed.name)
        .get();

    // Group topics by subjectId for round-robin interleaving
    final Map<String, List<Topic>> subjectTopics = {};
    for (final doc in topicSnap.docs) {
      final topic = Topic.fromMap(doc.data() as Map<String, dynamic>);
      subjectTopics.putIfAbsent(topic.subjectId, () => []).add(topic);
    }

    if (subjectTopics.isEmpty) return;

    // 3. Calculate daily capacity in minutes
    final dailyMinutes = (user.dailyStudyHours * 60).toInt();

    // 4. Flatten topics into an ordered queue (interleave subjects)
    final List<Topic> queue = _interleaveTopics(subjectTopics);

    // 5. Distribute across days
    final List<StudyTask> tasks = [];
    int dayOffset = 0;
    int queueIdx = 0;
    int minutesUsedToday = 0;

    while (queueIdx < queue.length && dayOffset < totalDays) {
      final topic = queue[queueIdx];
      final remaining = topic.estimatedMinutes;
      final dayDate = today.add(Duration(days: dayOffset));

      if (minutesUsedToday + remaining <= dailyMinutes) {
        tasks.add(StudyTask(
          id: _uuid.v4(),
          userId: user.id,
          topicId: topic.id,
          scheduledDate: dayDate,
          durationMinutes: remaining,
          isRevision: false,
        ));
        minutesUsedToday += remaining;
        queueIdx++;
      } else {
        dayOffset++;
        minutesUsedToday = 0;
      }
    }

    // 6. Write all tasks to Firestore in batches (max 500 per batch)
    const batchSize = 400;
    for (int i = 0; i < tasks.length; i += batchSize) {
      final batch = _db.batch();
      final chunk = tasks.skip(i).take(batchSize);
      for (final task in chunk) {
        batch.set(_studyTasks(user.id).doc(task.id), task.toMap());
      }
      await batch.commit();
    }
  }

  /// Interleaves topics across subjects (round-robin) for variety
  List<Topic> _interleaveTopics(Map<String, List<Topic>> subjectTopics) {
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

  /// Schedules SM-2 spaced revision tasks for a completed topic via Firestore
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
      batch.set(
          _revisionTasks(userId).doc(revTask.id), revTask.toMap());
    }
    await batch.commit();
  }
}
