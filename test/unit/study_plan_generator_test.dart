import 'package:flutter_test/flutter_test.dart';
import 'package:studeaze/core/models/app_models.dart';
import 'package:studeaze/core/services/study_plan_generator.dart';

Topic _topic(String id, String subjectId, {int minutes = 30}) => Topic(
      id: id,
      subjectId: subjectId,
      title: 'Topic $id',
      estimatedMinutes: minutes,
      orderIndex: 0,
    );

void main() {
  group('StudyPlanGenerator.interleaveTopics', () {
    test('single subject returns topics in order', () {
      final map = {
        'math': [_topic('m1', 'math'), _topic('m2', 'math'), _topic('m3', 'math')]
      };
      final result = StudyPlanGenerator.interleaveTopics(map);
      expect(result.map((t) => t.id).toList(), equals(['m1', 'm2', 'm3']));
    });

    test('two subjects are interleaved correctly', () {
      final map = {
        'math': [_topic('m1', 'math'), _topic('m2', 'math')],
        'english': [_topic('e1', 'english'), _topic('e2', 'english')],
      };
      final result = StudyPlanGenerator.interleaveTopics(map);
      expect(result.length, equals(4));
      expect(result.map((t) => t.subjectId).toSet(), containsAll(['math', 'english']));
    });

    test('unequal subject lists: longer subject fills remaining slots', () {
      final map = {
        'math': [_topic('m1', 'math'), _topic('m2', 'math'), _topic('m3', 'math')],
        'english': [_topic('e1', 'english')],
      };
      final result = StudyPlanGenerator.interleaveTopics(map);
      expect(result.length, equals(4));
      expect(result.where((t) => t.subjectId == 'english').length, equals(1));
      expect(result.where((t) => t.subjectId == 'math').length, equals(3));
    });

    test('empty map returns empty list', () {
      expect(StudyPlanGenerator.interleaveTopics({}), isEmpty);
    });

    test('subject with empty list is ignored', () {
      final map = {
        'math': [_topic('m1', 'math')],
        'empty': <Topic>[],
      };
      final result = StudyPlanGenerator.interleaveTopics(map);
      expect(result.length, equals(1));
      expect(result.first.id, equals('m1'));
    });
  });

  group('StudyPlanGenerator.buildPlanTasks', () {
    test('splits topics exceeding dailyMinutes across days without stalling', () {
      int counter = 0;
      final queue = [
        _topic('big', 'math', minutes: 150),
        _topic('next', 'bio', minutes: 30),
      ];
      final tasks = StudyPlanGenerator.buildPlanTasks(
        userId: 'u1',
        queue: queue,
        startDate: DateTime(2026, 12, 1),
        totalDays: 5,
        dailyMinutes: 60,
        generateId: () => 'task_${counter++}',
      );

      // 150 min split across 60 + 60 + 30, then 30 min topic fits on day 3!
      expect(tasks.where((t) => t.topicId == 'big').length, equals(3));
      expect(tasks.where((t) => t.topicId == 'next').length, equals(1));
      final totalMinutes = tasks.fold(0, (sum, t) => sum + t.durationMinutes);
      expect(totalMinutes, equals(180));
    });
  });
}
