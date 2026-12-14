import 'package:flutter_test/flutter_test.dart';
import 'package:studeaze/core/models/app_models.dart';
import 'package:studeaze/core/providers/analytics_provider.dart';

StudySession _session(String topicId, int confidence) => StudySession(
      id: 'session_${topicId}_$confidence',
      userId: 'user1',
      topicId: topicId,
      startedAt: DateTime.now(),
      confidenceRating: confidence,
    );

void main() {
  group('AnalyticsProvider.computeWeakTopicIds', () {
    test('returns empty list for no sessions', () {
      expect(AnalyticsProvider.computeWeakTopicIds([]), isEmpty);
    });

    test('identifies single weak topic', () {
      final sessions = [
        _session('topicA', 1),
        _session('topicB', 5),
        _session('topicC', 5),
      ];
      final weak = AnalyticsProvider.computeWeakTopicIds(sessions);
      expect(weak.first, equals('topicA'));
    });

    test('returns at most 3 weak topics', () {
      final sessions = [
        _session('t1', 1),
        _session('t2', 2),
        _session('t3', 2),
        _session('t4', 5),
        _session('t5', 5),
      ];
      final weak = AnalyticsProvider.computeWeakTopicIds(sessions);
      expect(weak.length, lessThanOrEqualTo(3));
    });

    test('averages multiple sessions for same topic', () {
      final sessions = [
        _session('topicA', 1),
        _session('topicA', 5), // avg = 3
        _session('topicB', 2), // avg = 2 — weaker
      ];
      final weak = AnalyticsProvider.computeWeakTopicIds(sessions);
      expect(weak.first, equals('topicB'));
    });

    test('ignores sessions without confidence rating', () {
      final sessionsWithNull = [
        StudySession(
          id: 's1',
          userId: 'user1',
          topicId: 'topicX',
          startedAt: DateTime.now(),
          confidenceRating: null,
        ),
      ];
      expect(AnalyticsProvider.computeWeakTopicIds(sessionsWithNull), isEmpty);
    });
  });

  group('AnalyticsProvider.computeSubjectMastery', () {
    test('computes per-subject mastery isolated by subject topics', () {
      final subjects = [
        Subject(id: 'math', userId: 'u1', name: 'Math', colorHex: 'FFFFFF', isCustom: false),
        Subject(id: 'bio', userId: 'u1', name: 'Bio', colorHex: 'FFFFFF', isCustom: false),
      ];
      final topicsBySubject = {
        'math': [Topic(id: 'm1', subjectId: 'math', title: 'Algebra', estimatedMinutes: 30)],
        'bio': [Topic(id: 'b1', subjectId: 'bio', title: 'Cells', estimatedMinutes: 30)],
      };
      final sessions = [
        _session('m1', 5), // mastery = 1.0
        _session('b1', 1), // mastery = 0.0
      ];

      final mastery = AnalyticsProvider.computeSubjectMastery(
        subjects,
        sessions,
        topicsBySubject: topicsBySubject,
      );

      expect(mastery['math'], equals(1.0));
      expect(mastery['bio'], equals(0.0));
    });
  });
}
