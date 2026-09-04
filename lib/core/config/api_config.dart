class ApiConfig {
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  static const String googleAiKey = String.fromEnvironment(
    'GOOGLE_AI_KEY',
    defaultValue: '',
  );

  static const String groqAiKey = String.fromEnvironment(
    'GROQ_API_KEY',
    defaultValue: '',
  );

  static const bool useGemini = false; // Switched back to Groq as per user request

  /// Returns the key for the currently active provider.
  static String get currentApiKey => useGemini ? googleAiKey : groqAiKey;
  /// Validates that all required environment variables are present.
  static void validate() {
    final missing = <String>[];
    if (supabaseUrl.isEmpty) missing.add('SUPABASE_URL');
    if (supabaseAnonKey.isEmpty) missing.add('SUPABASE_ANON_KEY');
    if (currentApiKey.isEmpty) {
      missing.add(useGemini ? 'GOOGLE_AI_KEY' : 'GROQ_API_KEY');
    }

    if (missing.isNotEmpty) {
      throw ConfigException(
        'Missing required environment variables:\n${missing.join(', ')}\n'
        'Please pass them using --dart-define during build.',
      );
    }
  }
}

class ConfigException implements Exception {
  final String message;
  ConfigException(this.message);

  @override
  String toString() => message;
}
