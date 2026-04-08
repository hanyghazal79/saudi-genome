class ApiConfig {
  // Development
  static const String devBaseUrl = 'http://localhost:8000';

  // Production
  // static const String prodBaseUrl = 'https://api.saudi-genome.sa';
  static String get prodBaseUrl {
    // Web build - use relative URL (same origin)
    if (const bool.fromEnvironment('dart.vm.product')) {
      // Production: API is at /api/ on same domain (nginx proxy)
      return '/api';
    }
    // Development
    return 'http://localhost:8000/api';
  }

  // Current environment
  static const bool isDevelopment = true; // Set to false for production

  static String get baseUrl => isDevelopment ? devBaseUrl : prodBaseUrl;

  static const Duration requestTimeout = Duration(seconds: 30);
}
