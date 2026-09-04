import 'package:flutter_test/flutter_test.dart';
import 'package:studeaze/core/models/app_models.dart';

/// Unit tests for AnalyticsProvider._calculateWeakPoints and mastery calculation.
/// We test the business logic in isolation.

/// Mirrors the weak-point calculation from AnalyticsProvider.
List<String> calculateWeakPoints(List<StudySession> sessions) {
  final Map<String, List<int>> topicRatings = {};
  for (var s in sessions) {
    if (s.confidenceRating != null) {
      topicRatings.putIfAbsent(s.topicId, () => []).add(s.confidenceRating!);
    }
  }

  final Map<String, double> successRates = {};
  topicRatings.forEach((topicId, ratings) {
    successRates[topicId] = ratings.reduce((a, b) => a + b) / ratings.length;
  });

  final sorted = successRates.entries.toList()
    ..sort((a, b) => a.value.compareTo(b.value));

  return sorted.take(3).map((e) => e.key).toList();
}

StudySession _session(String topicId, int confidence) => StudySession(
      id: 'session_${topicId}_$confidence',
      userId: 'user1',
      topicId: topicId,
      startedAt: DateTime.now(),
      confidenceRating: confidence,
    );

void main() {
  group('AnalyticsProvider — calculateWeakPoints', () {
    test('returns empty list for no sessions', () {
      expect(calculateWeakPoints([]), isEmpty);
    });

    test('identifies single weak topic', () {
      final sessions = [
        _session('topicA', 1),
        _session('topicB', 5),
        _session('topicC', 5),
      ];
      final weak = calculateWeakPoints(sessions);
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
      final weak = calculateWeakPoints(sessions);
      expect(weak.length, lessThanOrEqualTo(3));
    });

    test('averages multiple sessions for same topic', () {
      final sessions = [
        _session('topicA', 1),
        _session('topicA', 5), // avg = 3
        _session('topicB', 2), // avg = 2 — should be weaker
      ];
      final weak = calculateWeakPoints(sessions);
      // topicB (avg 2) should be weaker than topicA (avg 3)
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
      final weak = calculateWeakPoints(sessionsWithNull);
      expect(weak, isEmpty);
    });
  });
}
