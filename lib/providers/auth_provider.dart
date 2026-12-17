import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/auth_repository.dart';
import '../services/session_store.dart';
import '../services/notification_service.dart';

/*
 * Is provider ka maqsad login aur employee account state app mein share karna hai.
 */
class AuthProvider extends ChangeNotifier {
  /*
   * Is constructor ka maqsad API auth repository set karna ya test fake lena hai.
   */
  AuthProvider({AuthRepository? repository, SessionStore? sessionStore})
    : _repository = repository ?? ApiAuthRepository(),
      _sessionStore = sessionStore ?? SessionStore();

  final AuthRepository _repository;
  final SessionStore _sessionStore;

  String _employeeCode = '';
  String _employeeName = '';
  String _employeeImageUrl = '';
  String _authToken = '';
  String _password = '';
  String _loginError = '';

  bool _isPasswordVisible = false;
  bool _isLoading = false;
  bool _isAuthenticated = false;
  bool _isSessionRestored = false;

  /*
   * Is getter ka maqsad current signed-in employee ID dena hai.
   */
  String get employeeCode => _employeeCode;

  /*
   * Is getter ka maqsad current signed-in employee ka saved naam dena hai.
   */
  String get employeeName => _employeeName;

  // Profile image URL returned by the PHP API.
  String get employeeImageUrl => _employeeImageUrl;

  // Keep the returned API token in memory for later authenticated API calls.
  String get authToken => _authToken;

  String get loginError => _loginError;

  /*
   * Is getter ka maqsad login form ke current password ko read karwana hai.
   */
  String get password => _password;

  /*
   * Is getter ka maqsad password visibility ki current state dena hai.
   */
  bool get isPasswordVisible => _isPasswordVisible;

  /*
   * Is getter ka maqsad login request loading state dena hai.
   */
  bool get isLoading => _isLoading;

  /*
   * Is getter ka maqsad batana ke employee authenticated hai ya nahi.
   */
  bool get isAuthenticated => _isAuthenticated;

  bool get isSessionRestored => _isSessionRestored;

  Future<void> updateEmployeeImageUrl(String imageUrl) async {
    final normalizedUrl = imageUrl.trim();
    if (normalizedUrl.isEmpty) return;
    await _sessionStore.save(
      token: _authToken,
      employeeId: _employeeCode,
      employeeName: _employeeName,
      employeeImageUrl: normalizedUrl,
    );
    _employeeImageUrl = normalizedUrl;
    notifyListeners();
  }

  // Restore the saved session when the app starts; no password is stored.
  Future<void> restoreSession() async {
    if (_isSessionRestored) return;
    try {
      final saved = await _sessionStore.read();
      if (saved != null) {
        _authToken = saved['token']!;
        _employeeCode = saved['employee_id']!;
        _employeeName = saved['employee_name']!;
        _employeeImageUrl = saved['employee_image_url']!;
        _isAuthenticated = true;
      } else {
        await _sessionStore.clear();
      }
    } catch (_) {
      // If local storage is unavailable, safely return to the login screen.
      _authToken = '';
      _employeeCode = '';
      _employeeName = '';
      _employeeImageUrl = '';
      _isAuthenticated = false;
    } finally {
      _isSessionRestored = true;
      notifyListeners();
    }
  }

  /*
   * Is function ka maqsad login form ka employee code state mein rakhna hai.
   */
  void setEmployeeCode(String value) {
    _employeeCode = value;
    _loginError = '';
    notifyListeners();
  }

  /*
   * Is function ka maqsad login form ka password state mein rakhna hai.
   */
  void setPassword(String value) {
    _password = value;
    _loginError = '';
    notifyListeners();
  }

  /*
   * Is function ka maqsad password ko show ya hide karna hai.
   */
  void togglePasswordVisibility() {
    _isPasswordVisible = !_isPasswordVisible;
    notifyListeners();
  }

  /*
   * Is function ka maqsad credentials verify karke signed-in user load karna hai.
   */
  Future<bool> login() async {
    _loginError = '';
    _isAuthenticated = false;
    _employeeName = '';
    _employeeImageUrl = '';
    _authToken = '';
    if (_employeeCode.trim().isEmpty || _password.isEmpty) {
      _loginError = 'Enter your ERP number and password.';
      return false;
    }

    _isLoading = true;
    notifyListeners();

    try {
      final response = await _repository.authenticate(
        employeeId: _employeeCode.trim(),
        password: _password,
      );
      final user = response['data'];
      if (response['success'] != true || user is! Map<String, dynamic>) {
        _loginError = 'Login response did not contain employee data.';
        return false;
      }

      _employeeCode = user['erp_number']?.toString().trim() ?? '';
      _employeeName = user['name']?.toString().trim() ?? '';
      _employeeImageUrl = user['image_url']?.toString().trim() ?? '';
      _authToken = response['token']?.toString() ?? '';
      if (_employeeCode.isEmpty ||
          _employeeName.isEmpty ||
          _authToken.isEmpty) {
        _loginError = 'Login response is missing required employee details.';
        return false;
      }
      await _sessionStore.save(
        token: _authToken,
        employeeId: _employeeCode,
        employeeName: _employeeName,
        employeeImageUrl: _employeeImageUrl,
      );
      _isAuthenticated = true;
      NotificationService.requestPermissionAndRegister(_authToken);
      return true;
    } on ApiException catch (error) {
      _isAuthenticated = false;
      _loginError = error.message;
      return false;
    } catch (_) {
      _isAuthenticated = false;
      _loginError = 'Login could not be completed. Please try again.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /*
   * Is function ka maqsad logout par sensitive aur signed-in state clear karna hai.
   */
  Future<void> logout() async {
    _isAuthenticated = false;
    _employeeCode = '';
    _employeeName = '';
    _employeeImageUrl = '';
    _authToken = '';
    _password = '';
    _loginError = '';
    _isPasswordVisible = false;

    await _sessionStore.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _repository.close();
    super.dispose();
  }
}
