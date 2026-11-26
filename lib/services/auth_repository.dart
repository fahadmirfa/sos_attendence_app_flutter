import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

/*
 * Is interface ka maqsad auth storage ke liye zaroori operations define karna hai.
 */
abstract interface class AuthRepository {
  Future<bool> hasAccount(String employeeId);
  Future<void> createAccount({
    required String employeeId,
    required String name,
    required String password,
  });
  Future<bool> authenticate({
    required String employeeId,
    required String password,
  });
  Future<String?> employeeName(String employeeId);
}

/*
 * Is exception ka maqsad duplicate employee account ki wazeh error dena hai.
 */
class DuplicateAccountException implements Exception {
  /*
   * Is constructor ka maqsad duplicate account error instance banana hai.
   */
  const DuplicateAccountException();

  @override
  /*
   * Is function ka maqsad error ko readable message mein dikhana hai.
   */
  String toString() => 'An account with this Employee ID already exists.';
}

/// Local-only dummy authentication. Replace this implementation with a
/// Laravel-backed AuthRepository when its API contract is available.
/*
 * Is class ka maqsad local storage mein test employee credentials manage karna hai.
 */
class LocalAuthRepository implements AuthRepository {
  static const _storageKey = 'dummy_auth_accounts_v1';

  Future<SharedPreferences> get _preferences => SharedPreferences.getInstance();

  /*
   * Is function ka maqsad saved accounts read karke safe map return karna hai.
   */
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
  /*
   * Is function ka maqsad check karna hai ke employee ID pehle se saved hai.
   */
  Future<bool> hasAccount(String employeeId) async {
    final accounts = await _readAccounts();
    return accounts.containsKey(employeeId.trim());
  }

  @override
  /*
   * Is function ka maqsad employee credentials aur naam local storage mein save karna hai.
   */
  Future<void> createAccount({
    required String employeeId,
    required String name,
    required String password,
  }) async {
    final normalizedId = employeeId.trim();
    final normalizedName = name.trim();
    if (normalizedId.isEmpty || normalizedName.isEmpty || password.isEmpty) {
      throw ArgumentError('Employee name, ID, and password are required.');
    }

    final accounts = await _readAccounts();
    if (accounts.containsKey(normalizedId)) {
      throw const DuplicateAccountException();
    }

    final salt = _createSalt();
    accounts[normalizedId] = <String, String>{
      'name': normalizedName,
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
  /*
   * Is function ka maqsad diye gaye employee credentials ki tasdeeq karna hai.
   */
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

  @override
  /*
   * Is function ka maqsad saved employee record se uska naam hasil karna hai.
   */
  Future<String?> employeeName(String employeeId) async {
    final account = (await _readAccounts())[employeeId.trim()];
    if (account is! Map) return null;
    final name = account['name'];
    return name is String && name.trim().isNotEmpty ? name.trim() : null;
  }

  /*
   * Is function ka maqsad password hash ke liye random salt tayar karna hai.
   */
  String _createSalt() {
    final random = Random.secure();
    return List<int>.generate(
      16,
      (_) => random.nextInt(256),
    ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  }

  /*
   * Is function ka maqsad salt ke sath password ka hash banana hai.
   */
  String _passwordHash(String salt, String password) =>
      sha256.convert(utf8.encode('$salt$password')).toString();
}
