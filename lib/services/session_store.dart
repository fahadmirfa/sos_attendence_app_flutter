import 'package:shared_preferences/shared_preferences.dart';

// Simple device-local storage for the active login session.
class SessionStore {
  static const _tokenKey = 'auth_session_token';
  static const _employeeIdKey = 'auth_session_employee_id';
  static const _employeeNameKey = 'auth_session_employee_name';
  static const _employeeImageKey = 'auth_session_employee_image_url';

  Future<void> save({
    required String token,
    required String employeeId,
    required String employeeName,
    required String employeeImageUrl,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_tokenKey, token);
    await preferences.setString(_employeeIdKey, employeeId);
    await preferences.setString(_employeeNameKey, employeeName);
    await preferences.setString(_employeeImageKey, employeeImageUrl);
  }

  Future<Map<String, String>?> read() async {
    final preferences = await SharedPreferences.getInstance();
    final token = preferences.getString(_tokenKey);
    final employeeId = preferences.getString(_employeeIdKey);
    final employeeName = preferences.getString(_employeeNameKey);
    final employeeImageUrl = preferences.getString(_employeeImageKey);

    if (token == null ||
        token.isEmpty ||
        employeeId == null ||
        employeeId.isEmpty ||
        employeeName == null ||
        employeeName.isEmpty) {
      return null;
    }

    return <String, String>{
      'token': token,
      'employee_id': employeeId,
      'employee_name': employeeName,
      'employee_image_url': employeeImageUrl ?? '',
    };
  }

  Future<void> clear() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_tokenKey);
    await preferences.remove(_employeeIdKey);
    await preferences.remove(_employeeNameKey);
    await preferences.remove(_employeeImageKey);
  }
}
