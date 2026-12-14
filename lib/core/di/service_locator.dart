import 'package:get_it/get_it.dart';
import '../services/analytics_service.dart';
import '../services/rag_service.dart';
import '../services/document_service.dart';
import '../services/notification_service.dart';
import '../services/nudge_engine.dart';
import '../services/study_plan_generator.dart';
import '../services/connectivity_service.dart';
import '../repositories/chat_repository.dart';
import '../repositories/subject_repository.dart';
import '../repositories/schedule_repository.dart';
import '../repositories/session_repository.dart';
import '../repositories/flashcard_repository.dart';
import '../services/offline_queue_service.dart';

final GetIt getIt = GetIt.instance;

/// Configures and registers all application services and repositories.
/// Call [ServiceLocator.setup] once at app startup before runApp.
class ServiceLocator {
  ServiceLocator._();

  static Future<void> setup() async {
    // ─── Services ──────────────────────────────────────────────────────────
    getIt.registerLazySingleton<AnalyticsService>(() => AnalyticsService.instance);
    getIt.registerLazySingleton<NotificationService>(() => NotificationService());
    getIt.registerLazySingleton<RagService>(() => RagService());
    getIt.registerLazySingleton<DocumentService>(() => DocumentService());
    getIt.registerLazySingleton<NudgeEngine>(() => NudgeEngine());
    getIt.registerLazySingleton<StudyPlanGenerator>(() => StudyPlanGenerator());
    getIt.registerLazySingleton<ConnectivityService>(() => ConnectivityService());
    getIt.registerLazySingleton<OfflineQueueService>(() => OfflineQueueService());

    // ─── Repositories ──────────────────────────────────────────────────────
    getIt.registerLazySingleton<ChatRepository>(() => ChatRepository());
    getIt.registerLazySingleton<SubjectRepository>(() => SubjectRepository());
    getIt.registerLazySingleton<ScheduleRepository>(() => ScheduleRepository());
    getIt.registerLazySingleton<SessionRepository>(() => SessionRepository());
    getIt.registerLazySingleton<FlashcardRepository>(() => FlashcardRepository());

    // ─── Configure observability & offline replay ──────────────────────────
    await getIt<AnalyticsService>().configure();
    try {
      await getIt<OfflineQueueService>().init();
    } catch (_) {
      // Non-fatal in unit-test environments without sqflite platform channels
    }
  }
}
