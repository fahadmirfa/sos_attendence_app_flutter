import 'package:flutter/material.dart';

import '../services/auth_repository.dart';

/*
 * Is provider ka maqsad login aur employee account state app mein share karna hai.
 */
class AuthProvider extends ChangeNotifier {
  /*
   * Is constructor ka maqsad auth repository set karna ya local repository lena hai.
   */
  AuthProvider({AuthRepository? repository})
    : _repository = repository ?? LocalAuthRepository();

  final AuthRepository _repository;

  String _employeeCode = '';
  String _employeeName = '';
  String _password = '';

  bool _isPasswordVisible = false;
  bool _isLoading = false;
  bool _isAuthenticated = false;

  /*
   * Is getter ka maqsad current signed-in employee ID dena hai.
   */
  String get employeeCode => _employeeCode;

  /*
   * Is getter ka maqsad current signed-in employee ka saved naam dena hai.
   */
  String get employeeName => _employeeName;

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

  /*
   * Is function ka maqsad login form ka employee code state mein rakhna hai.
   */
  void setEmployeeCode(String value) {
    _employeeCode = value;
    notifyListeners();
  }

  /*
   * Is function ka maqsad login form ka password state mein rakhna hai.
   */
  void setPassword(String value) {
    _password = value;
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
    if (_employeeCode.trim().isEmpty || _password.isEmpty) {
      return false;
    }

    _isLoading = true;
    notifyListeners();

    try {
      final authenticated = await _repository.authenticate(
        employeeId: _employeeCode.trim(),
        password: _password,
      );
      _isAuthenticated = authenticated;
      if (authenticated) {
        _employeeCode = _employeeCode.trim();
        _employeeName = await _repository.employeeName(_employeeCode) ?? '';
      }
      return authenticated;
    } catch (_) {
      _isAuthenticated = false;
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /*
   * Is function ka maqsad registration se pehle account maujood hona check karna hai.
   */
  Future<bool> hasLocalAccount(String employeeId) =>
      _repository.hasAccount(employeeId);

  /*
   * Is function ka maqsad naya employee account local repository mein save karna hai.
   */
  Future<void> createLocalAccount({
    required String employeeId,
    required String name,
    required String password,
  }) => _repository.createAccount(
    employeeId: employeeId,
    name: name,
    password: password,
  );

  /*
   * Is function ka maqsad registration ke baad login form ko employee ID se bharna hai.
   */
  void prepareLogin(String employeeId) {
    _employeeCode = employeeId.trim();
    _employeeName = '';
    _password = '';
    _isAuthenticated = false;
    notifyListeners();
  }

  /*
   * Is function ka maqsad logout par sensitive aur signed-in state clear karna hai.
   */
  void logout() {
    _isAuthenticated = false;
    _employeeCode = '';
    _employeeName = '';
    _password = '';
    _isPasswordVisible = false;

    notifyListeners();
  }
}
