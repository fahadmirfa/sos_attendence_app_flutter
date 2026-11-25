
import 'package:flutter/material.dart';

import '../services/auth_repository.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider({AuthRepository? repository})
    : _repository = repository ?? LocalAuthRepository();

  final AuthRepository _repository;

  String _employeeCode = '';
  String _password = '';

  bool _isPasswordVisible = false;
  bool _isLoading = false;
  bool _isAuthenticated = false;

  String get employeeCode => _employeeCode;
  String get password => _password;

  bool get isPasswordVisible => _isPasswordVisible;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _isAuthenticated;

  void setEmployeeCode(String value) {
    _employeeCode = value;
    notifyListeners();
  }

  void setPassword(String value) {
    _password = value;
    notifyListeners();
  }

  void togglePasswordVisibility() {
    _isPasswordVisible = !_isPasswordVisible;
    notifyListeners();
  }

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
      if (authenticated) _employeeCode = _employeeCode.trim();
      return authenticated;
    } catch (_) {
      _isAuthenticated = false;
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> hasLocalAccount(String employeeId) =>
      _repository.hasAccount(employeeId);

  Future<void> createLocalAccount({
    required String employeeId,
    required String password,
  }) => _repository.createAccount(
    employeeId: employeeId,
    password: password,
  );

  void prepareLogin(String employeeId) {
    _employeeCode = employeeId.trim();
    _password = '';
    _isAuthenticated = false;
    notifyListeners();
  }

  void logout() {
    _isAuthenticated = false;
    _employeeCode = '';
    _password = '';
    _isPasswordVisible = false;

    notifyListeners();
  }
}
