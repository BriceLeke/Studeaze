import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../models/app_models.dart';
import '../repositories/subject_repository.dart';
import '../repositories/session_repository.dart';
import '../repositories/archive_repository.dart';

/// Manages subjects, topics, and confidence-weighted progress.
/// Replaces the subject-related portions of the old StudyProvider.
class SubjectProvider extends ChangeNotifier {
  final SubjectRepository _repo = SubjectRepository();
  final SessionRepository _sessionRepo = SessionRepository();
  final ArchiveRepository _archiveRepo = ArchiveRepository();
  final _uuid = const Uuid();

  List<Subject> _subjects = [];
  final Map<String, List<Topic>> _topicsBySubject = {};

  // Lazy-loaded tracking: record which subjects have had topics fetched
  final Set<String> _loadedTopicSubjectIds = {};

  List<Subject> get subjects => _subjects;
  Map<String, List<Topic>> get topicsBySubject => _topicsBySubject;

  // ─── Lazy Loading ──────────────────────────────────────────────────────────

  /// Loads only active subjects for the user (not archived ones), and loads their topics.
  Future<void> loadSubjects(String userId) async {
    try {
      final all = await _repo.getSubjects(userId);
      _subjects = all.where((s) => s.termId == null).toList();
      await loadAllTopics(userId);
    } catch (e) {
      debugPrint('SubjectProvider error: $e');
      _subjects = [];
    }
    notifyListeners();
  }

  /// Loads all topics for the user in one query and indexes them by subjectId.
  Future<void> loadAllTopics(String userId) async {
    try {
      final allTopics = await _repo.getAllTopicsForUser(userId);
      _topicsBySubject.clear();
      _loadedTopicSubjectIds.clear();
      for (final topic in allTopics) {
        _topicsBySubject.putIfAbsent(topic.subjectId, () => []).add(topic);
        _loadedTopicSubjectIds.add(topic.subjectId);
      }
      for (final list in _topicsBySubject.values) {
        list.sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
      }
    } catch (e) {
      debugPrint('SubjectProvider error (loadAllTopics): $e');
    }
  }

  /// Loads topics for a specific subject on demand (when opening that subject).
  Future<void> loadTopicsForSubject(String userId, String subjectId) async {
    if (_loadedTopicSubjectIds.contains(subjectId)) return;
    try {
      _topicsBySubject[subjectId] = await _repo.getTopicsForSubject(userId, subjectId);
      _loadedTopicSubjectIds.add(subjectId);
    } catch (e) {
      debugPrint('SubjectProvider error (topics): $e');
      _topicsBySubject[subjectId] = [];
    }
    notifyListeners();
  }

  /// Forces a re-fetch of topics for a subject (used after edits).
  Future<void> refreshTopicsForSubject(String userId, String subjectId) async {
    _topicsBySubject[subjectId] = await _repo.getTopicsForSubject(userId, subjectId);
    notifyListeners();
  }

  // ─── Progress ──────────────────────────────────────────────────────────────

  /// Confidence-weighted progress for a subject.
  Future<double> getWeightedSubjectProgress(String subjectId, String userId) async {
    final topics = _topicsBySubject[subjectId] ?? await _repo.getTopicsForSubject(userId, subjectId);
    if (topics.isEmpty) return 0.0;

    double totalWeight = 0.0;
    double earnedWeight = 0.0;

    for (final topic in topics) {
      const baseWeight = 1.0;
      totalWeight += baseWeight;

      if (topic.status == TopicStatus.completed) {
        final sessions = await _sessionRepo.getSessionsForTopic(userId, topic.id);
        if (sessions.isNotEmpty) {
          // Average confidence of all sessions for this topic
          final ratings = sessions
              .where((s) => s.confidenceRating != null)
              .map((s) => s.confidenceRating!)
              .toList();
          if (ratings.isNotEmpty) {
            final avgConfidence = ratings.reduce((a, b) => a + b) / ratings.length;
            // Map 1-5 confidence → 0.40 - 1.00 weight multiplier
            final multiplier = 0.4 + (avgConfidence - 1) * 0.15;
            earnedWeight += baseWeight * multiplier;
          } else {
            earnedWeight += baseWeight * 0.70; // neutral baseline
          }
        } else {
          earnedWeight += baseWeight * 0.70;
        }
      }
    }
    return totalWeight == 0 ? 0.0 : earnedWeight / totalWeight;
  }

  /// Simple (non-confidence-weighted) progress — used for AI context injection.
  double getSubjectProgress(String userId, String subjectId) {
    final topics = _topicsBySubject[subjectId] ?? [];
    if (topics.isEmpty) return 0.0;
    return topics.where((t) => t.status == TopicStatus.completed).length / topics.length;
  }

  int get completedTopicsCount {
    int count = 0;
    for (final topics in _topicsBySubject.values) {
      count += topics.where((t) => t.status == TopicStatus.completed).length;
    }
    return count;
  }

  int get totalTopicsCount {
    int count = 0;
    for (final topics in _topicsBySubject.values) {
      count += topics.length;
    }
    return count;
  }

  double get syllabusPercentage {
    if (totalTopicsCount == 0) return 0;
    return completedTopicsCount / totalTopicsCount;
  }

  // ─── CRUD ──────────────────────────────────────────────────────────────────

  Future<Subject> addSubject({
    required String userId,
    required String name,
    required String colorHex,
    bool isCustom = true,
  }) async {
    final subject = Subject(
      id: _uuid.v4(),
      userId: userId,
      name: name,
      colorHex: colorHex,
      isCustom: isCustom,
    );
    await _repo.addSubject(subject);
    _subjects.add(subject);
    notifyListeners();
    return subject;
  }

  Future<void> updateSubject(Subject subject) async {
    await _repo.updateSubject(subject);
    final idx = _subjects.indexWhere((s) => s.id == subject.id);
    if (idx != -1) _subjects[idx] = subject;
    notifyListeners();
  }

  Future<void> deleteSubject(String userId, String subjectId) async {
    await _repo.deleteSubject(userId, subjectId);
    _subjects.removeWhere((s) => s.id == subjectId);
    _topicsBySubject.remove(subjectId);
    _loadedTopicSubjectIds.remove(subjectId);
    notifyListeners();
  }

  Future<Topic> addTopic({
    required String userId,
    required String subjectId,
    required String title,
    required int estimatedMinutes,
    int orderIndex = 0,
    String? subtopics,
  }) async {
    final topic = Topic(
      id: _uuid.v4(),
      subjectId: subjectId,
      title: title,
      estimatedMinutes: estimatedMinutes,
      orderIndex: orderIndex,
      subtopics: subtopics,
    );
    await _repo.addTopic(userId, topic);
    _topicsBySubject[subjectId] = [...(_topicsBySubject[subjectId] ?? []), topic];
    notifyListeners();
    return topic;
  }

  Future<void> updateTopic(String userId, Topic topic) async {
    await _repo.updateTopic(userId, topic);
    final list = _topicsBySubject[topic.subjectId];
    if (list != null) {
      final idx = list.indexWhere((t) => t.id == topic.id);
      if (idx != -1) list[idx] = topic;
    }
    notifyListeners();
  }

  Future<void> deleteTopic(String userId, String subjectId, String topicId) async {
    await _repo.deleteTopic(userId, topicId);
    _topicsBySubject[subjectId]?.removeWhere((t) => t.id == topicId);
    notifyListeners();
  }

  /// Archives current active subjects into a historical term.
  Future<void> archiveCurrentTerm(String userId, String termName) async {
    if (_subjects.isEmpty) return;
    await _archiveRepo.archiveTerm(
      userId: userId,
      termName: termName,
      activeSubjects: _subjects,
    );
    _subjects.clear();
    _topicsBySubject.clear();
    _loadedTopicSubjectIds.clear();
    notifyListeners();
  }

  void clear() {
    _subjects.clear();
    _topicsBySubject.clear();
    _loadedTopicSubjectIds.clear();
    notifyListeners();
  }
}
