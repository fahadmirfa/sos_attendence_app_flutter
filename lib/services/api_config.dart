import 'package:flutter/foundation.dart';

/*
 * Is class ka maqsad API URL aur verification settings ko markazi jagah dena hai.
 */
class ApiConfig {
  // Override at build time with --dart-define=APP_ENV=production and
  // --dart-define=API_BASE_URL=https://your-api.example.com.
  static const String environment = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'development',
  );

  static const String _developmentBaseUrl = 'http://119.159.165.2:8000';
  static const String _configuredBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
  );

  // This is only a transport credential. A value embedded in a mobile app is
  // extractable; use backend authentication as an access gate, not app identity.
  static const String apiToken = String.fromEnvironment('API_BEARER_TOKEN');
  static const int maxVerificationAttempts = int.fromEnvironment(
    'MAX_VERIFICATION_ATTEMPTS',
    defaultValue: 5,
  );
  static const int maxEnrollmentImageBytes = 5 * 1024 * 1024;

  /*
   * Is getter ka maqsad ghalat retry limit ko request se pehle rokna hai.
   */
  /*
   * Is getter ka maqsad retry limit valid ho tabhi uski value return karna hai.
   */
  static int get validatedMaxVerificationAttempts {
    if (maxVerificationAttempts < 1 || maxVerificationAttempts > 10) {
      throw StateError('MAX_VERIFICATION_ATTEMPTS must be between 1 and 10.');
    }
    return maxVerificationAttempts;
  }

  /*
   * Is getter ka maqsad current environment ke liye sahi server URL dena hai.
   */
  /*
   * Is getter ka maqsad selected environment ka verified base URL dena hai.
   */
  static String get baseUrl => resolveBaseUrl(environment, _configuredBaseUrl);

  @visibleForTesting
  /*
   * Is function ka maqsad environment ke mutabiq API URL validate karna hai.
   */
  static String resolveBaseUrl(String environment, String configuredBaseUrl) {
    final configured = configuredBaseUrl.trim();
    if (environment == 'production') {
      if (configured.isEmpty) {
        throw StateError('API_BASE_URL is required in production.');
      }
      final uri = Uri.tryParse(configured);
      if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
        throw StateError('Production API_BASE_URL must be a valid HTTPS URL.');
      }
      return configured.replaceFirst(RegExp(r'/+$'), '');
    }

    if (environment != 'development') {
      throw StateError('APP_ENV must be development or production.');
    }
    if (configured.isEmpty) return _developmentBaseUrl;
    final uri = Uri.tryParse(configured);
    if (uri == null ||
        !{'http', 'https'}.contains(uri.scheme) ||
        uri.host.isEmpty) {
      throw StateError('API_BASE_URL must be a valid HTTP or HTTPS URL.');
    }
    return configured.replaceFirst(RegExp(r'/+$'), '');
  }

  static Map<String, String> get authenticationHeaders => apiToken.isEmpty
      ? const <String, String>{}
      : <String, String>{'Authorization': 'Bearer $apiToken'};

  static String get attendanceVerify => '$baseUrl/api/v1/attendance/verify';
  static String get employeeRegistration =>
      '$baseUrl/api/v1/employees/register';
  static String get livenessVerify => '$baseUrl/api/v1/liveness/verify';
  static String get health => '$baseUrl/health';
}
