import 'package:supabase_flutter/supabase_flutter.dart';

/// Service to handle Supabase client access.
class SupabaseService {
  static final SupabaseService _instance = SupabaseService._internal();
  factory SupabaseService() => _instance;
  SupabaseService._internal();

  SupabaseClient get client => Supabase.instance.client;

  /// Helper to check if a user is logged in via Supabase.
  bool get isAuthenticated => client.auth.currentSession != null;

  /// Current Supabase User.
  User? get currentUser => client.auth.currentUser;
}
