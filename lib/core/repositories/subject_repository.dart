import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/app_models.dart';

/// Repository for all Subject and Topic database operations.
/// Providers should call this instead of DatabaseHelper directly.
class SubjectRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference _subjects(String userId) =>
      _db.collection('users').doc(userId).collection('subjects');

  CollectionReference _topics(String userId) =>
      _db.collection('users').doc(userId).collection('topics');

  // ─── Subjects ──────────────────────────────────────────────────────────────

  Future<List<Subject>> getSubjects(String userId) async {
    final snapshot = await _subjects(userId).get();
    return snapshot.docs
        .map((doc) => Subject.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }

  Future<Subject?> getSubjectById(String userId, String id) async {
    final doc = await _subjects(userId).doc(id).get();
    if (!doc.exists) return null;
    return Subject.fromMap(doc.data() as Map<String, dynamic>);
  }

  Future<void> addSubject(Subject subject) =>
      _subjects(subject.userId).doc(subject.id).set(subject.toMap());

  Future<void> updateSubject(Subject subject) =>
      _subjects(subject.userId).doc(subject.id).update(subject.toMap());

  Future<void> deleteSubject(String userId, String id) =>
      _subjects(userId).doc(id).delete();

  // ─── Topics ────────────────────────────────────────────────────────────────

  Future<List<Topic>> getTopicsForSubject(String userId, String subjectId) async {
    final snapshot = await _topics(userId).where('subjectId', isEqualTo: subjectId).get();
    return snapshot.docs
        .map((doc) => Topic.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }

  Future<List<Topic>> getAllTopicsForUser(String userId) async {
    final snapshot = await _topics(userId).get();
    return snapshot.docs
        .map((doc) => Topic.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }

  Future<Topic?> getTopicById(String userId, String id) async {
    final doc = await _topics(userId).doc(id).get();
    if (!doc.exists) return null;
    return Topic.fromMap(doc.data() as Map<String, dynamic>);
  }

  Future<void> addTopic(String userId, Topic topic) =>
      _topics(userId).doc(topic.id).set(topic.toMap());

  Future<void> updateTopic(String userId, Topic topic) =>
      _topics(userId).doc(topic.id).update(topic.toMap());

  Future<void> deleteTopic(String userId, String id) =>
      _topics(userId).doc(id).delete();

  /// Returns the completion progress (0.0 to 1.0) for a subject,
  /// based purely on topic completion status.
  Future<double> getSubjectProgress(String userId, String subjectId) async {
    final topics = await getTopicsForSubject(userId, subjectId);
    if (topics.isEmpty) return 0.0;
    final completed = topics.where((t) => t.status == TopicStatus.completed).length;
    return completed / topics.length;
  }
}
