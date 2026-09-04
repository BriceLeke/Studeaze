import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:google_generative_ai/google_generative_ai.dart';
import '../models/app_models.dart';
import '../repositories/schedule_repository.dart';
import 'notification_service.dart';
import '../config/api_config.dart';

/// Proactive AI nudge engine.
/// After login, this checks the user's study state and fires a
/// personalized recommendation notification if they are falling behind.
class NudgeEngine {
  final ScheduleRepository _scheduleRepo = ScheduleRepository();
  final NotificationService _notif = NotificationService();

  // ── Public entry point ────────────────────────────────────────────────────

  /// Call this once per app launch after the user profile is loaded.
  Future<void> runCheck(AppUser user, String apiKey) async {
    try {
      final overdue = await _scheduleRepo.getOverdueTasks(user.id);
      final daysSinceActivity = await _daysSinceLastSession(user.id);
      final daysToExam = user.examDate?.difference(DateTime.now()).inDays;

      final shouldNudge = overdue.length >= 2 ||
          daysSinceActivity >= 2 ||
          (daysToExam != null && daysToExam <= 14 && overdue.isNotEmpty);

      if (!shouldNudge) return;

      final message = await _generateNudge(
        user: user,
        overdueTasks: overdue,
        daysSinceActivity: daysSinceActivity,
        daysToExam: daysToExam,
        apiKey: apiKey,
      );

      await _notif.showInstantNotification(
        id: 9001,
        title: '📚 Studeaze AI has a message',
        body: message,
      );
    } catch (e) {
      // Nudge engine is non-critical — swallow all errors silently
    }
  }

  // ── Private helpers ───────────────────────────────────────────────────────

  Future<int> _daysSinceLastSession(String userId) async {
    try {
      final sessions = await _scheduleRepo.getLastSession(userId);
      if (sessions == null) return 999;
      return DateTime.now().difference(sessions).inDays;
    } catch (_) {
      return 0;
    }
  }

  Future<String> _generateNudge({
    required AppUser user,
    required List<StudyTask> overdueTasks,
    required int daysSinceActivity,
    required int? daysToExam,
    required String apiKey,
  }) async {
    final examInfo = daysToExam != null
        ? 'The exam is in $daysToExam days.'
        : 'No exam date is set yet.';
    final overdueInfo = overdueTasks.isNotEmpty
        ? '${overdueTasks.length} study tasks are overdue.'
        : 'No overdue tasks.';
    final activityInfo = daysSinceActivity >= 2
        ? 'The student has not studied in $daysSinceActivity days.'
        : '';

    final prompt =
        'You are Studeaze AI, a friendly but firm study coach for a student named ${user.name}. '
        'Write ONE short, motivating push notification message (max 120 characters) '
        'to encourage them to get back on track. Be specific, warm, and actionable.\n\n'
        'Context: $examInfo $overdueInfo $activityInfo\n\n'
        'Reply with ONLY the notification body text, nothing else.';

    if (ApiConfig.useGemini) {
      final model = GenerativeModel(
        model: 'gemini-1.5-flash',
        apiKey: apiKey.isNotEmpty ? apiKey : ApiConfig.googleAiKey,
      );
      final response = await model.generateContent([Content.text(prompt)]);
      if (response.text != null && response.text!.isNotEmpty) {
        return response.text!.trim();
      }
    } else {
      final String groqKey = apiKey.isNotEmpty ? apiKey : ApiConfig.groqAiKey;
      const String groqUrl = 'https://api.groq.com/openai/v1/chat/completions';
      final response = await http.post(
        Uri.parse(groqUrl),
        headers: {
          'Authorization': 'Bearer $groqKey',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'model': 'llama-3.3-70b-versatile',
          'messages': [
            {'role': 'user', 'content': prompt}
          ],
          'max_tokens': 60,
          'temperature': 0.8,
        }),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return (data['choices'][0]['message']['content'] as String).trim();
      }
    }
    
    return 'You have ${overdueTasks.length} tasks waiting. Studeaze AI believes in you! 💪';
  }
}
