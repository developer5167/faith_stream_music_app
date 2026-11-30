class AppConfig {
  // Build environment, set from config/<env>.json:
  //   flutter run   --dart-define-from-file=config/dev.json
  //   flutter build appbundle --dart-define-from-file=config/prod.json ...
  // A build without a config file is a production build.
  static const String environment = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'prod',
  );
  static const bool isProduction = environment == 'prod';

  /// Sentry DSN for crash and error reports; empty turns reporting off.
  static const String sentryDsn = String.fromEnvironment('SENTRY_DSN');

  /// Push topic for this build. Staging and production share a Firebase
  /// project, so staging broadcasts go to staging_* topics (the backend
  /// uses the same names, see faithstream-backend src/config/appEnv.js).
  static String topic(String name, [String env = environment]) =>
      env == 'prod' ? name : '${env}_$name';

  // Versioned API (the backend also answers at /api for older builds).
  // Plain http only works in debug builds; release builds require https.
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://api.faithstream.sotersystems.in/api/v1',
  );

  // Endpoints (relative to baseUrl)
  static const String authEndpoint = '/auth';
  static const String homeEndpoint = '/home';
  static const String songsEndpoint = '/songs';
  static const String albumsEndpoint = '/albums';
  static const String artistsEndpoint = '/artists';
  static const String subscriptionsEndpoint = '/subscriptions';
  static const String streamEndpoint = '/stream';
  static const String complaintsEndpoint = '/complaints';
  static const String adminEndpoint = '/admin';
  static const String uploadEndpoint = '/upload';
  static const String payoutsEndpoint = '/payouts';

  // Storage Keys
  static const String tokenKey = 'auth_token';
  static const String refreshTokenKey = 'refresh_token';
  static const String userKey = 'user_data';
  static const String themeKey = 'theme_mode';
  static const String onboardingKey = 'onboarding_completed';

  // App Info
  static const String appName = 'FaithStream';
  static const String appVersion = '1.0.0';

  // Timeouts
  static const Duration connectionTimeout = Duration(seconds: 30);
  static const Duration receiveTimeout = Duration(seconds: 30);

  // Pagination
  static const int pageSize = 20;

  // Audio
  static const int audioQualityHigh = 320; // kbps
  static const int audioQualityNormal = 128;
  static const int audioQualityLow = 64;

  // Cache
  static const Duration cacheExpiry = Duration(hours: 24);
  static const int maxCacheSize = 100; // MB
}
