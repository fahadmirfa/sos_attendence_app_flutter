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

  static const String _developmentBaseUrl =
      'http://sosbusinessanalysis.com:8000';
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

  // Use the current test endpoint; production builds must supply HTTPS.
  static const String _configuredLoginApiUrl = String.fromEnvironment(
    'LOGIN_API_URL',
    defaultValue:
        'http://sosbusinessanalysis.com/sosattendance_app/backend/api/login.php',
  );

  static String get loginApiUrl =>
      resolveLoginApiUrl(environment, _configuredLoginApiUrl);

  // Testing request token from the current PHP API contract; override at build time.
  static const String loginRequestToken = String.fromEnvironment(
    'LOGIN_REQUEST_TOKEN',
    defaultValue: 'abc123',
  );

  static const String companyOfficesApiUrl = String.fromEnvironment(
    'COMPANY_OFFICES_API_URL',
    defaultValue:
        'http://sosbusinessanalysis.com/sosattendance_app/backend/api/company_offices.php',
  );

  static const String markAttendanceApiUrl = String.fromEnvironment(
    'MARK_ATTENDANCE_API_URL',
    defaultValue:
        'http://sosbusinessanalysis.com/sosattendance_app/backend/api/attendance/mark_attendance.php',
  );

  static const String checkAttendanceApiUrl = String.fromEnvironment(
    'CHECK_ATTENDANCE_API_URL',
    defaultValue:
        'http://sosbusinessanalysis.com/sosattendance_app/backend/api/attendance/check_attendance.php',
  );

  static const String attendanceHistoryApiUrl = String.fromEnvironment(
    'ATTENDANCE_HISTORY_API_URL',
    defaultValue:
        'http://sosbusinessanalysis.com/sosattendance_app/backend/api/attendance/attendance_history.php',
  );

  static const String officialVisitApplyApiUrl = String.fromEnvironment(
    'OFFICIAL_VISIT_APPLY_API_URL',
    defaultValue:
        'http://sosbusinessanalysis.com/sosattendance_app/backend/api/attendance/official_visit/apply_official_visit.php',
  );
  static const String officialVisitHistoryApiUrl = String.fromEnvironment(
    'OFFICIAL_VISIT_HISTORY_API_URL',
    defaultValue:
        'http://sosbusinessanalysis.com/sosattendance_app/backend/api/attendance/official_visit/official_visit_history.php',
  );
  static const String
  officialVisitHistoryDetailsApiUrl = String.fromEnvironment(
    'OFFICIAL_VISIT_HISTORY_DETAILS_API_URL',
    defaultValue:
        'http://sosbusinessanalysis.com/sosattendance_app/backend/api/attendance/official_visit/official_visit_history_details.php',
  );

  static const String updateFcmApiUrl = String.fromEnvironment(
    'UPDATE_FCM_API_URL',
    defaultValue:
        'http://sosbusinessanalysis.com/sosattendance_app/backend/api/update_fcm.php',
  );

  static const String notificationsHistoryApiUrl = String.fromEnvironment(
    'NOTIFICATIONS_HISTORY_API_URL',
    defaultValue:
        'http://sosbusinessanalysis.com/sosattendance_app/backend/api/notifications_history.php',
  );

  static const String editProfileImageApiUrl = String.fromEnvironment(
    'EDIT_PROFILE_IMAGE_API_URL',
    defaultValue:
        'http://sosbusinessanalysis.com/sosattendance_app/backend/api/profile_setting/edit_image.php',
  );

  @visibleForTesting
  static String resolveLoginApiUrl(String environment, String configuredUrl) {
    final uri = Uri.tryParse(configuredUrl.trim());
    if (uri == null ||
        uri.host.isEmpty ||
        !{'http', 'https'}.contains(uri.scheme)) {
      throw StateError('LOGIN_API_URL must be a valid HTTP or HTTPS URL.');
    }
    if (environment == 'production' && uri.scheme != 'https') {
      throw StateError('Production LOGIN_API_URL must use HTTPS.');
    }
    return configuredUrl.trim();
  }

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
