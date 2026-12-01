import 'api_service.dart';

// Auth contract is a JSON map so the API can change without app model classes.
abstract interface class AuthRepository {
  Future<Map<String, dynamic>> authenticate({
    required String employeeId,
    required String password,
  });

  void close();
}

// PHP login is the source of account data. Face enrollment runs after login on Home.
class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  final ApiService _apiService;

  @override
  Future<Map<String, dynamic>> authenticate({
    required String employeeId,
    required String password,
  }) async {
    final loginResponse = await _apiService.loginEmployee(
      erpNumber: employeeId,
      password: password,
    );

    // Read fields from the provided response map; no DTO/model layer is added.
    final user = loginResponse['data'];
    final token = loginResponse['token'];
    if (user is! Map<String, dynamic> || token is! String || token.isEmpty) {
      throw const ApiException(
        'Login response is missing employee data or token.',
        kind: ApiFailureKind.invalidResponse,
      );
    }

    final erpNumber = user['erp_number']?.toString().trim() ?? '';
    final employeeName = user['name']?.toString().trim() ?? '';
    if (erpNumber.isEmpty || erpNumber != employeeId.trim()) {
      throw const ApiException(
        'Login response employee number is missing or does not match.',
        kind: ApiFailureKind.invalidResponse,
      );
    }
    if (employeeName.isEmpty) {
      throw const ApiException(
        'Login response does not include the employee name.',
        kind: ApiFailureKind.invalidResponse,
      );
    }

    return loginResponse;
  }

  @override
  void close() => _apiService.close();
}
