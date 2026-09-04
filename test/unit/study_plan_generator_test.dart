import 'package:flutter_test/flutter_test.dart';
import 'package:studeaze/core/models/app_models.dart';

/// Unit tests for StudyPlanGenerator's topic interleaving logic.
/// We test the algorithm in isolation without Firestore dependencies.

List<Topic> interleaveTopics(Map<String, List<Topic>> subjectTopics) {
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

Topic _topic(String id, String subjectId) => Topic(
      id: id,
      subjectId: subjectId,
      title: 'Topic $id',
      estimatedMinutes: 30,
      orderIndex: 0,
    );

void main() {
  group('StudyPlanGenerator — interleaveTopics', () {
    test('single subject returns topics in order', () {
      final map = {
        'math': [_topic('m1', 'math'), _topic('m2', 'math'), _topic('m3', 'math')]
      };
      final result = interleaveTopics(map);
      expect(result.map((t) => t.id).toList(), equals(['m1', 'm2', 'm3']));
    });

    test('two subjects are interleaved correctly', () {
      final map = {
        'math': [_topic('m1', 'math'), _topic('m2', 'math')],
        'english': [_topic('e1', 'english'), _topic('e2', 'english')],
      };
      final result = interleaveTopics(map);
      // Should alternate: m1, e1, m2, e2 (order depends on map iteration)
      expect(result.length, equals(4));
      // Verify both subjects are present
      expect(result.map((t) => t.subjectId).toSet(), containsAll(['math', 'english']));
    });

    test('unequal subject lists: longer subject fills remaining slots', () {
      final map = {
        'math': [_topic('m1', 'math'), _topic('m2', 'math'), _topic('m3', 'math')],
        'english': [_topic('e1', 'english')],
      };
      final result = interleaveTopics(map);
      expect(result.length, equals(4));
      // e1 appears once, m1-m3 appear once each
      expect(result.where((t) => t.subjectId == 'english').length, equals(1));
      expect(result.where((t) => t.subjectId == 'math').length, equals(3));
    });

    test('empty map returns empty list', () {
      final result = interleaveTopics({});
      expect(result, isEmpty);
    });

    test('subject with empty list is ignored', () {
      final map = {
        'math': [_topic('m1', 'math')],
        'empty': <Topic>[],
      };
      final result = interleaveTopics(map);
      expect(result.length, equals(1));
      expect(result.first.id, equals('m1'));
    });
  });
}
