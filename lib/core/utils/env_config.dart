class EnvConfig {
  EnvConfig._();

  /// Enable Firebase runtime initialization (`--dart-define=USE_FIREBASE=true`)
  static const bool useFirebase = bool.fromEnvironment(
    'USE_FIREBASE',
    defaultValue: true,
  );

  /// Google Maps & Places API Key injected via `--dart-define=GOOGLE_MAPS_API_KEY=...`
  /// Never commit live production keys directly into source control.
  static const String googleMapsApiKey = String.fromEnvironment(
    'GOOGLE_MAPS_API_KEY',
    defaultValue: '',
  );

  /// Enable Firebase App Check debug provider in local dev builds
  static const bool useAppCheckDebug = bool.fromEnvironment(
    'USE_APP_CHECK_DEBUG',
    defaultValue: false,
  );

  static bool get hasMapsKey => googleMapsApiKey.trim().isNotEmpty;
}
