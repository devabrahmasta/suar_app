/// Compile-time configuration injected via `--dart-define` or `--dart-define-from-file=.env`.
class AppConfig {
  AppConfig._();

  static const String backendUrl = String.fromEnvironment(
    'BACKEND_URL',
    defaultValue: 'https://lintangnv-suar-backend.hf.space',
  );

  static const String geminiApiKey = String.fromEnvironment('GEMINI_API_KEY');

  static const String geminiModel = String.fromEnvironment(
    'GEMINI_MODEL',
    defaultValue: 'gemini-3.5-flash-lite',
  );

  static const String geminiFallbackModel = String.fromEnvironment(
    'GEMINI_FALLBACK_MODEL',
    defaultValue: 'gemini-2.5-flash',
  );

  static const String orsApiKey = String.fromEnvironment('ORS_API_KEY');
}
