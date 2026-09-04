import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'core/providers/app_provider.dart';
import 'core/providers/subject_provider.dart';
import 'core/providers/schedule_provider.dart';
import 'core/providers/analytics_provider.dart';
import 'core/providers/flashcard_provider.dart';
import 'core/providers/chat_provider.dart';
import 'core/services/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'core/error/app_error_boundary.dart';
import 'core/di/service_locator.dart';
import 'core/repositories/chat_repository.dart';
import 'features/splash/splash_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/config/api_config.dart';
import 'core/error/config_error_screen.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  debugPrint("Handling a background message: ${message.messageId}");
}

void main() {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    try {
      ApiConfig.validate();
    } on ConfigException catch (e) {
      runApp(ConfigErrorScreen(exception: e));
      return;
    }

    // ── Safe Startup Sequence ─────────────────────────────────────────────
    // We add timeouts and try-catch to each block to ensure the app 
    // never hangs on a "dark screen" even if services fail.
    
    try {
      await Future.wait([
        _initializeSupabase().timeout(const Duration(seconds: 5)),
        _initializeFirebase().timeout(const Duration(seconds: 7)),
        ServiceLocator.setup().timeout(const Duration(seconds: 4)),
      ]);
      
      // Secondary initializations
      await NotificationService().init().timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('[Init] Non-fatal startup warning: $e');
    }

    runApp(const AppErrorBoundary(child: StudeazeApp()));
  }, (error, stack) {
    debugPrint('[FATAL] Uncaught async error: $error');
    if (!kDebugMode) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    }
  });
}

Future<void> _initializeSupabase() async {
  try {
    await Supabase.initialize(
      url: ApiConfig.supabaseUrl,
      anonKey: ApiConfig.supabaseAnonKey,
    );
  } catch (e) {
    debugPrint('[Supabase] Init failed: $e');
  }
}

Future<void> _initializeFirebase() async {
  try {
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    FlutterError.onError = (FlutterErrorDetails details) {
      FlutterError.presentError(details);
      if (!kDebugMode) {
        FirebaseCrashlytics.instance.recordFlutterFatalError(details);
      }
    };
  } catch (e) {
    debugPrint('[Firebase] Init failed: $e');
  }
}

class StudeazeApp extends StatelessWidget {
  const StudeazeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppProvider()),
        ChangeNotifierProvider(create: (_) => SubjectProvider()),
        ChangeNotifierProvider(create: (_) => ScheduleProvider()),
        ChangeNotifierProvider(create: (_) => AnalyticsProvider()),
        ChangeNotifierProvider(create: (_) => FlashcardProvider()),
        ChangeNotifierProvider(
          create: (_) => ChatProvider(repo: ChatRepository()),
        ),
      ],
      child: MaterialApp(
        title: 'Studeaze',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.dark,
        home: const SplashScreen(),
      ),
    );
  }
}
