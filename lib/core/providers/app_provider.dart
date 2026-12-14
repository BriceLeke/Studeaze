import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:uuid/uuid.dart';
import '../models/app_models.dart';
import '../services/study_plan_generator.dart';
import '../services/notification_service.dart';
import '../services/nudge_engine.dart';
import '../services/analytics_service.dart';
import '../services/rag_service.dart';
import '../theme/app_theme.dart';
import '../config/api_config.dart';
import '../di/service_locator.dart';
// Note: DatabaseHelper removed — all user data is now in Firestore

class AppProvider extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late final StudyPlanGenerator _planGen = getIt<StudyPlanGenerator>();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  late final NotificationService _notifService = getIt<NotificationService>();
  late final NudgeEngine _nudgeEngine = getIt<NudgeEngine>();
  late final AnalyticsService _analytics = getIt<AnalyticsService>();
  final _uuid = const Uuid();

  AppUser? _currentUser;
  bool _isLoading = false;
  String? _error;
  bool _onboardingComplete = false;

  AppProvider() {
    _listenToAuthChanges();
  }

  AppUser? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get onboardingComplete => _onboardingComplete;
  bool get isLoggedIn => _currentUser != null;

  void _listenToAuthChanges() {
    _auth.authStateChanges().listen((User? firebaseUser) async {
      if (firebaseUser == null) {
        _currentUser = null;
        _onboardingComplete = false;
        notifyListeners();
      } else {
        await _syncUserProfile(firebaseUser);
      }
    });
  }

  Future<void> _syncUserProfile(User firebaseUser) async {
    final doc = await _firestore.collection('users').doc(firebaseUser.uid).get();
    if (doc.exists) {
      _currentUser = AppUser.fromMap(doc.data()!);
      _onboardingComplete = _currentUser!.examType.isNotEmpty && _currentUser!.examDate != null;
    } else {
      // Create a basic profile if it doesn't exist yet
      final newUser = AppUser(
        id: firebaseUser.uid,
        name: firebaseUser.displayName ?? 'Student',
        email: firebaseUser.email ?? '',
        passwordHash: '', // Not used for Firebase Auth
        examType: '',
        prepLevel: 'intermediate',
        dailyStudyHours: 2.0,
        createdAt: DateTime.now(),
      );
      await _firestore.collection('users').doc(newUser.id).set(newUser.toMap());
      _currentUser = newUser;
      _onboardingComplete = false;
    }

    // Register FCM Token for Phase A
    final token = await _notifService.getFcmToken();
    if (token != null && _currentUser != null) {
      await _firestore.collection('users').doc(_currentUser!.id).update({
        'fcmToken': token,
      });
    }

    // Trigger Proactive Nudge Engine
    if (_currentUser != null) {
      // Use the environment key or a placeholder for dev
      final apiKey = ApiConfig.currentApiKey;
      _nudgeEngine.runCheck(_currentUser!, apiKey);
    }

    notifyListeners();
  }

  // ─── Auth ─────────────────────────────────────────────────────────────────

  /// Converts a phone number input into a proxy email identifier while passing
  /// standard email addresses through unchanged.
  static String normalizeAuthIdentifier(String input) {
    String authEmail = input.trim();
    if (!authEmail.contains('@')) {
      final digits = authEmail.replaceAll(RegExp(r'\D'), '');
      if (digits.isNotEmpty) {
        authEmail = '$digits@studeaze.phone.com';
      }
    }
    return authEmail;
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    _setLoading(true);
    final authEmail = normalizeAuthIdentifier(email);
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: authEmail,
        password: password,
      );
      if (credential.user != null) {
        await credential.user!.updateDisplayName(name);
        final user = AppUser(
          id: credential.user!.uid,
          name: name,
          email: email,
          passwordHash: '',
          examType: '',
          prepLevel: 'intermediate',
          dailyStudyHours: 2.0,
          createdAt: DateTime.now(),
        );
        await _firestore.collection('users').doc(user.id).set(user.toMap());
        _currentUser = user;
        _analytics.logSignUp(method: email.contains('@') ? 'email' : 'phone');
        _analytics.setUserId(user.id);
        _setLoading(false);
        return true;
      }
      return false;
    } on FirebaseAuthException catch (e) {
      _analytics.recordError(e, e.stackTrace, reason: 'registration_failed');
      _setError(e.message ?? 'Registration failed.');
      return false;
    } catch (e, s) {
      _analytics.recordError(e, s, reason: 'registration_unknown');
      _setError('Registration failed. Please try again.');
      return false;
    }
  }

  Future<bool> login({required String email, required String password}) async {
    _setLoading(true);
    final authEmail = normalizeAuthIdentifier(email);
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: authEmail,
        password: password,
      );
      if (credential.user != null) {
        await _syncUserProfile(credential.user!);
        _analytics.logLogin(method: email.contains('@') ? 'email' : 'phone');
        _analytics.setUserId(credential.user!.uid);
        _setLoading(false);
        return true;
      }
      return false;
    } on FirebaseAuthException catch (e) {
      _analytics.recordError(e, e.stackTrace, reason: 'login_failed');
      _setError(e.message ?? 'Login failed.');
      return false;
    } catch (e, s) {
      _analytics.recordError(e, s, reason: 'login_unknown');
      _setError('Login failed. Please try again.');
      return false;
    }
  }

  Future<bool> signInWithGoogle() async {
    _setLoading(true);
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        _setLoading(false);
        return false;
      }

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final OAuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential = await _auth.signInWithCredential(credential);
      if (userCredential.user != null) {
        await _syncUserProfile(userCredential.user!);
        _setLoading(false);
        return true;
      }
      return false;
    } catch (e) {
      _setError('Google Sign-In failed: $e');
      return false;
    }
  }

  Future<bool> sendPasswordResetEmail(String email) async {
    final trimmed = email.trim();
    if (trimmed.isEmpty || !trimmed.contains('@')) {
      _setError('Please enter a valid email address to reset your password.');
      return false;
    }
    _setLoading(true);
    try {
      await _auth.sendPasswordResetEmail(email: trimmed);
      _setLoading(false);
      return true;
    } on FirebaseAuthException catch (e) {
      _setError(e.message ?? 'Could not send password reset email.');
      return false;
    } catch (_) {
      _setError('Could not send password reset email. Please try again.');
      return false;
    }
  }

  Future<void> logout() async {
    await _auth.signOut();
    await _googleSignIn.signOut();
    _currentUser = null;
    _onboardingComplete = false;
    notifyListeners();
  }

  /// Permanently deletes the current user's data across Firestore, Supabase RAG,
  /// and Firebase Auth (required by Google Play User Data policy).
  Future<bool> deleteAccount({String? password}) async {
    final user = _auth.currentUser;
    if (user == null) {
      _setError('No signed-in user found.');
      return false;
    }
    _setLoading(true);
    try {
      // Re-authenticate if password was supplied or if signed in with Google
      final providerIds = user.providerData.map((p) => p.providerId).toList();
      if (password != null && password.isNotEmpty && user.email != null) {
        final cred = EmailAuthProvider.credential(
          email: user.email!,
          password: password,
        );
        await user.reauthenticateWithCredential(cred);
      } else if (providerIds.contains('google.com')) {
        final googleUser = await _googleSignIn.signIn();
        if (googleUser != null) {
          final googleAuth = await googleUser.authentication;
          final cred = GoogleAuthProvider.credential(
            accessToken: googleAuth.accessToken,
            idToken: googleAuth.idToken,
          );
          await user.reauthenticateWithCredential(cred);
        }
      }

      // Delete all Firestore user subcollections in batches
      final uid = user.uid;
      const subcollections = [
        'subjects',
        'topics',
        'study_tasks',
        'revision_tasks',
        'sessions',
        'flashcards',
        'chats',
        'terms',
      ];
      final userDocRef = _firestore.collection('users').doc(uid);
      for (final col in subcollections) {
        final snap = await userDocRef.collection(col).get();
        const batchSize = 400;
        for (int i = 0; i < snap.docs.length; i += batchSize) {
          final batch = _firestore.batch();
          for (final doc in snap.docs.skip(i).take(batchSize)) {
            batch.delete(doc.reference);
          }
          await batch.commit();
        }
      }
      await userDocRef.delete();

      // Best-effort cleanup of user's indexed RAG chunks in Supabase
      try {
        await getIt<RagService>().deleteUserDocuments(uid);
      } catch (_) {}

      await user.delete();
      await _googleSignIn.signOut();
      _currentUser = null;
      _onboardingComplete = false;
      _setLoading(false);
      return true;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        _setError('REAUTH_REQUIRED');
      } else {
        _setError(e.message ?? 'Could not delete account.');
      }
      return false;
    } catch (e, s) {
      _analytics.recordError(e, s, reason: 'delete_account_failed');
      _setError('Failed to delete account. Please try again.');
      return false;
    }
  }

  Future<bool> tryAutoLogin() async {
    final user = _auth.currentUser;
    if (user != null) {
      await _syncUserProfile(user);
      return true;
    }
    return false;
  }



  // ─── Onboarding ───────────────────────────────────────────────────────────

  Future<void> completeOnboarding({
    required String examType,
    required DateTime examDate,
    required String prepLevel,
    required double dailyHours,
    required List<String> subjectNames,
  }) async {
    if (_currentUser == null) return;
    _setLoading(true);

    final updated = _currentUser!.copyWith(
      examType: examType,
      examDate: examDate,
      prepLevel: prepLevel,
      dailyStudyHours: dailyHours,
    );

    // Persist user profile update to Firestore
    await _firestore
        .collection('users')
        .doc(updated.id)
        .update(updated.toMap());
    _currentUser = updated;

    // Create initial subjects in Firestore using batched write
    final colors = AppColors.subjectColors;
    final batch = _firestore.batch();
    final subjectsCol =
        _firestore.collection('users').doc(_currentUser!.id).collection('subjects');
    for (int i = 0; i < subjectNames.length; i++) {
      final sub = Subject(
        id: _uuid.v4(),
        userId: _currentUser!.id,
        name: subjectNames[i],
        colorHex: colors[i % colors.length].toARGB32().toRadixString(16).padLeft(6, '0'),
        isCustom: false,
      );
      batch.set(subjectsCol.doc(sub.id), sub.toMap());
    }
    await batch.commit();

    _onboardingComplete = true;
    _setLoading(false);
  }

  Future<void> updateUserProfile(AppUser updated) async {
    await _firestore.collection('users').doc(updated.id).update(updated.toMap());
    _currentUser = updated;
    notifyListeners();
  }

  Future<void> generateStudyPlan() async {
    if (_currentUser == null) return;
    await _planGen.generatePlan(_currentUser!);
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  void _setLoading(bool val) {
    _isLoading = val;
    _error = null;
    notifyListeners();
  }

  void _setError(String msg) {
    _isLoading = false;
    _error = msg;
    notifyListeners();
  }
}
