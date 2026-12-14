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

  /// Optional backend proxy URL (e.g. Supabase Edge Function) to keep AI keys off-device.
  static const String aiProxyUrl = String.fromEnvironment(
    'AI_PROXY_URL',
    defaultValue: '',
  );

  /// Public compliance & support links (overridable via --dart-define).
  static const String privacyPolicyUrl = String.fromEnvironment(
    'PRIVACY_POLICY_URL',
    defaultValue: 'https://github.com/BriceLeke/Studeaze/blob/main/PRIVACY_POLICY.md',
  );

  static const String termsOfServiceUrl = String.fromEnvironment(
    'TERMS_URL',
    defaultValue: 'https://github.com/BriceLeke/Studeaze/blob/main/TERMS_OF_SERVICE.md',
  );

  static const String supportEmail = String.fromEnvironment(
    'SUPPORT_EMAIL',
    defaultValue: 'support@leketech.com',
  );

  static const bool useGemini = false; // Switched back to Groq as per user request

  static bool get hasAiProxy => aiProxyUrl.isNotEmpty;
  static bool get hasGoogleAiKey => googleAiKey.isNotEmpty;

  /// Returns the key for the currently active provider.
  static String get currentApiKey => useGemini ? googleAiKey : groqAiKey;

  /// Validates that all required environment variables are present.
  static void validate() {
    final missing = <String>[];
    if (supabaseUrl.isEmpty) missing.add('SUPABASE_URL');
    if (supabaseAnonKey.isEmpty) missing.add('SUPABASE_ANON_KEY');
    if (!hasAiProxy && currentApiKey.isEmpty) {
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
