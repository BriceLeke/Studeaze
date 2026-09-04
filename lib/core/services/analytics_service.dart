import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Centralised analytics & crash reporting service.
/// All event logging for production observability passes through here.
class AnalyticsService {
  AnalyticsService._();
  static final AnalyticsService instance = AnalyticsService._();

  final FirebaseAnalytics _analytics = FirebaseAnalytics.instance;
  final FirebaseCrashlytics _crashlytics = FirebaseCrashlytics.instance;

  // ─── Crashlytics ─────────────────────────────────────────────────────────

  Future<void> configure() async {
    // Only enable crash collection in release mode
    await _crashlytics.setCrashlyticsCollectionEnabled(!kDebugMode);
  }

  Future<void> setUserId(String userId) async {
    await _crashlytics.setUserIdentifier(userId);
    await _analytics.setUserId(id: userId);
  }

  void recordError(dynamic exception, StackTrace? stack, {
    String? reason,
    bool fatal = false,
  }) {
    if (!kDebugMode) {
      _crashlytics.recordError(exception, stack, reason: reason, fatal: fatal);
    }
    debugPrint('[ERROR] $reason: $exception');
  }

  void recordFlutterError(FlutterErrorDetails details) {
    if (!kDebugMode) {
      _crashlytics.recordFlutterFatalError(details);
    }
  }

  // ─── Analytics Events ────────────────────────────────────────────────────

  Future<void> logLogin({String method = 'email'}) async {
    await _analytics.logLogin(loginMethod: method);
  }

  Future<void> logSignUp({String method = 'email'}) async {
    await _analytics.logSignUp(signUpMethod: method);
  }

  Future<void> logAiQuery({required String queryType}) async {
    await _analytics.logEvent(
      name: 'ai_query',
      parameters: {'query_type': queryType},
    );
  }

  Future<void> logDocumentUpload({required String fileType}) async {
    await _analytics.logEvent(
      name: 'document_upload',
      parameters: {'file_type': fileType},
    );
  }

  Future<void> logStudySessionStarted({required String topicId}) async {
    await _analytics.logEvent(
      name: 'study_session_started',
      parameters: {'topic_id': topicId},
    );
  }

  Future<void> logStudySessionCompleted({
    required String topicId,
    required int durationMinutes,
    int? confidenceRating,
  }) async {
    await _analytics.logEvent(
      name: 'study_session_completed',
      parameters: {
        'topic_id': topicId,
        'duration_minutes': durationMinutes,
        'confidence_rating': ?confidenceRating,
      },
    );
  }

  Future<void> logScreenView({required String screenName}) async {
    await _analytics.logScreenView(screenName: screenName);
  }

  Future<void> logOnboardingCompleted() async {
    await _analytics.logTutorialComplete();
  }
}
