import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/app_models.dart';

/// Repository for StudySession analytics operations via Firestore.
/// Data is scoped under users/{userId}/sessions.
class SessionRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference _sessions(String userId) =>
      _db.collection('users').doc(userId).collection('sessions');

  Future<void> addSession(StudySession session) =>
      _sessions(session.userId).doc(session.id).set(session.toMap());

  Future<void> updateSession(StudySession session) =>
      _sessions(session.userId).doc(session.id).update(session.toMap());

  Future<List<StudySession>> getSessions(String userId) async {
    final snapshot = await _sessions(userId)
        .orderBy('startedAt', descending: true)
        .get();
    return snapshot.docs
        .map((doc) => StudySession.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }

  Future<List<StudySession>> getSessionsForTopic(String userId, String topicId) async {
    final snapshot = await _sessions(userId)
        .where('topicId', isEqualTo: topicId)
        .get();
    return snapshot.docs
        .map((doc) => StudySession.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }

  Future<int> getTotalMinutes(String userId) async {
    final snapshot = await _sessions(userId).get();
    int total = 0;
    for (var doc in snapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;
      total += (data['minutesLogged'] as num?)?.toInt() ?? 0;
    }
    return total;
  }

  Future<int> getTodayMinutes(String userId) async {
    final now = DateTime.now();
    final todayStr = now.toIso8601String().split('T')[0];
    
    final snapshot = await _sessions(userId)
        .where('startedAt', isGreaterThanOrEqualTo: todayStr)
        .get();
        
    int total = 0;
    for (var doc in snapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;
      final startedAt = DateTime.parse(data['startedAt']);
      if (_isSameDay(startedAt, now)) {
        total += (data['minutesLogged'] as num?)?.toInt() ?? 0;
      }
    }
    return total;
  }

  bool _isSameDay(DateTime d1, DateTime d2) =>
      d1.year == d2.year && d1.month == d2.month && d1.day == d2.day;
}
