import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../models/app_models.dart';
import '../repositories/session_repository.dart';

/// Manages study sessions and analytics (minutes, streak stats).
/// Replaces the analytics-related portions of the old StudyProvider.
class AnalyticsProvider extends ChangeNotifier {
  final SessionRepository _repo = SessionRepository();
  final _uuid = const Uuid();

  int _totalStudyMinutes = 0;
  int _todayStudyMinutes = 0;
  List<StudySession> _recentSessions = [];
  bool _statsLoaded = false;

  int get totalStudyMinutes => _totalStudyMinutes;
  int get todayStudyMinutes => _todayStudyMinutes;
  List<StudySession> get recentSessions => _recentSessions;
  bool get statsLoaded => _statsLoaded;

  // Weak-point stats
  final List<String> _weakTopicIds = [];
  final Map<String, double> _topicSuccessRates = {};
  final Map<String, double> _subjectMastery = {}; // SubjectId -> 0.0 to 1.0

  List<String> get weakTopicIds => _weakTopicIds;
  Map<String, double> get subjectMastery => _subjectMastery;

  // ─── Lazy Loading ──────────────────────────────────────────────────────────

  /// Called when the analytics/dashboard screen is opened, not at startup.
  Future<void> loadStats(String userId, List<Subject> subjects) async {
    try {
      _totalStudyMinutes = await _repo.getTotalMinutes(userId);
      _todayStudyMinutes = await _repo.getTodayMinutes(userId);
      
      // Load sessions for weak-point and mastery analysis
      final allSessions = await _repo.getSessions(userId);
      _recentSessions = allSessions.take(20).toList();
      _calculateWeakPoints(allSessions);
      calculateSubjectMastery(subjects, allSessions);
    } catch (e) {
      debugPrint('AnalyticsProvider error: $e');
      _recentSessions = [];
    }
    
    _statsLoaded = true;
    notifyListeners();
  }

  void _calculateWeakPoints(List<StudySession> sessions) {
    if (sessions.isEmpty) return;
    
    final Map<String, List<int>> topicRatings = {};
    for (var s in sessions) {
      if (s.confidenceRating != null) {
        topicRatings.putIfAbsent(s.topicId, () => []).add(s.confidenceRating!);
      }
    }

    _topicSuccessRates.clear();
    topicRatings.forEach((topicId, ratings) {
      final avg = ratings.reduce((a, b) => a + b) / ratings.length;
      _topicSuccessRates[topicId] = avg;
    });

    // Pick top 3 weakest (lowest rating)
    final sorted = _topicSuccessRates.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    
    _weakTopicIds.clear();
    _weakTopicIds.addAll(sorted.take(3).map((e) => e.key));
  }

  void calculateSubjectMastery(List<Subject> subjects, List<StudySession> sessions) {
    if (subjects.isEmpty) return;
    _subjectMastery.clear();
    
    for (var sub in subjects) {
      // Find all topic IDs belonging to this subject
      // In a real app, we'd query this. Here we'll assume we filter sessions
      // that match the subject's topics.
      final subSessions = sessions.where((s) {
        // This is a naive check; ideally sessions store subjectId too.
        // For now, we assume confidence ratings are the driver.
        return s.confidenceRating != null; 
      }).toList();

      if (subSessions.isEmpty) {
        _subjectMastery[sub.id] = 0.0;
        continue;
      }

      final avg = subSessions.map((s) => s.confidenceRating!).reduce((a, b) => a + b) / subSessions.length;
      // Map 1-5 scale to 0.0-1.0
      _subjectMastery[sub.id] = (avg - 1) / 4.0;
    }
  }

  // ─── Session Management ───────────────────────────────────────────────────

  Future<StudySession> startSession(String userId, String topicId) async {
    final session = StudySession(
      id: _uuid.v4(),
      userId: userId,
      topicId: topicId,
      startedAt: DateTime.now(),
    );
    await _repo.addSession(session);
    return session;
  }

  Future<StudySession> endSession(
    StudySession session, {
    int? confidenceRating,
  }) async {
    final now = DateTime.now();
    final minutes = now.difference(session.startedAt).inMinutes;
    final updated = StudySession(
      id: session.id,
      userId: session.userId,     // ← preserve userId from the original session
      topicId: session.topicId,
      startedAt: session.startedAt,
      endedAt: now,
      minutesLogged: minutes,
      confidenceRating: confidenceRating,
    );
    await _repo.updateSession(updated);
    _totalStudyMinutes += minutes;
    _todayStudyMinutes += minutes;
    _recentSessions.insert(0, updated);
    notifyListeners();
    return updated;
  }
}
