import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract interface class AuthRepository {
  Future<bool> hasAccount(String employeeId);
  Future<void> createAccount({
    required String employeeId,
    required String password,
  });
  Future<bool> authenticate({
    required String employeeId,
    required String password,
  });
}

class DuplicateAccountException implements Exception {
  const DuplicateAccountException();

  @override
  String toString() => 'An account with this Employee ID already exists.';
}

/// Local-only dummy authentication. Replace this implementation with a
/// Laravel-backed AuthRepository when its API contract is available.
class LocalAuthRepository implements AuthRepository {
  static const _storageKey = 'dummy_auth_accounts_v1';

  Future<SharedPreferences> get _preferences =>
      SharedPreferences.getInstance();

  Future<Map<String, dynamic>> _readAccounts() async {
    final encoded = (await _preferences).getString(_storageKey);
    if (encoded == null || encoded.isEmpty) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(encoded);
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      // Treat malformed dummy data as an empty account store.
    }
    return <String, dynamic>{};
  }

  @override
  Future<bool> hasAccount(String employeeId) async {
    final accounts = await _readAccounts();
    return accounts.containsKey(employeeId.trim());
  }

  @override
  Future<void> createAccount({
    required String employeeId,
    required String password,
  }) async {
    final normalizedId = employeeId.trim();
    if (normalizedId.isEmpty || password.isEmpty) {
      throw ArgumentError('Employee ID and password are required.');
    }

    final accounts = await _readAccounts();
    if (accounts.containsKey(normalizedId)) {
      throw const DuplicateAccountException();
    }

    final salt = _createSalt();
    accounts[normalizedId] = <String, String>{
      'salt': salt,
      'password_hash': _passwordHash(salt, password),
    };
    final saved = await (await _preferences).setString(
      _storageKey,
      jsonEncode(accounts),
    );
    if (!saved) {
      throw StateError('Local account could not be saved.');
    }
  }

  @override
  Future<bool> authenticate({
    required String employeeId,
    required String password,
  }) async {
    final account = (await _readAccounts())[employeeId.trim()];
    if (account is! Map) return false;
    final salt = account['salt'];
    final expectedHash = account['password_hash'];
    if (salt is! String || expectedHash is! String) return false;
    return _passwordHash(salt, password) == expectedHash;
  }

  String _createSalt() {
    final random = Random.secure();
    return List<int>.generate(16, (_) => random.nextInt(256))
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  String _passwordHash(String salt, String password) =>
      sha256.convert(utf8.encode('$salt$password')).toString();
}
