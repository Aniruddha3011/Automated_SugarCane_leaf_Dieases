class ClerkConfig {
  ClerkConfig._();

  /// Existing Clerk Application ID (must not be replaced).
  static const String applicationId = 'app_3NlldfFmepH1DLuTZfgtz31trXZ';

  /// Publishable key for Clerk app app_3NlldfFmepH1DLuTZfgtz31trXZ.
  /// Can be overridden at build/run time via:
  /// flutter run --dart-define=CLERK_PUBLISHABLE_KEY=pk_live_...
  static const String publishableKey = String.fromEnvironment(
    'CLERK_PUBLISHABLE_KEY',
    defaultValue: 'pk_test_ZW5nYWdlZC1qb2V5LTIyNjkuY2xlcmsuYWNjb3VudHMuZGV2JA',
  );

  static bool get isConfigured =>
      publishableKey.startsWith('pk_test_') ||
      publishableKey.startsWith('pk_live_');
}
