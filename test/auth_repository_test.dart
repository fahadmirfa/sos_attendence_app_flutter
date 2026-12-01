import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sos_attendence_app/providers/auth_provider.dart';
import 'package:sos_attendence_app/services/api_service.dart';
import 'package:sos_attendence_app/services/auth_repository.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  const loginResponse = <String, dynamic>{
    'success': true,
    'message': 'Login successful',
    'token': 'test-jwt',
    'data': <String, dynamic>{
      'id': '17971',
      'name': 'Test Employee',
      'erp_number': '103227',
      'image_url': 'https://images.example.test/employee.jpg',
      'status': 'active',
    },
  };

  test('PHP login map downloads profile image and enrolls it in Python', () async {
    var requestNumber = 0;
    final service = ApiService(
      client: MockClient((request) async {
        requestNumber++;
        if (requestNumber == 1) {
          expect(request.method, 'POST');
          expect(request.url.path, endsWith('/backend/api/login.php'));
          expect(request.headers['content-type'], 'application/json');
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['erp_number'], '103227');
          expect(body['password'], 'pass-for-test');
          expect(body['token'], 'abc123');
          return http.Response(jsonEncode(loginResponse), 200);
        }
        if (requestNumber == 2) {
          expect(request.method, 'GET');
          expect(request.url.host, 'images.example.test');
          return http.Response.bytes(
            Uint8List.fromList([0xff, 0xd8, 0xff, 0xd9]),
            200,
            headers: {'content-type': 'image/jpeg'},
          );
        }

        expect(request.method, 'POST');
        expect(request.url.path, '/api/v1/employees/register');
        expect(request.url.queryParameters['employee_id'], '103227');
        final body = latin1.decode(request.bodyBytes);
        expect(body, contains('name="image"'));
        expect(body, contains('filename="employee.jpg"'));
        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'Employee registered successfully',
            'employee_id': '103227',
          }),
          200,
        );
      }),
    );
    final repository = ApiAuthRepository(apiService: service);
    addTearDown(repository.close);

    final result = await repository.authenticate(
      employeeId: '103227',
      password: 'pass-for-test',
    );

    expect(result, loginResponse);
    expect(requestNumber, 3);
  });

  test('repeat login treats existing Python face enrollment as already ready', () async {
    var requests = 0;
    final service = ApiService(
      client: MockClient((request) async {
        requests++;
        if (requests == 1) return http.Response(jsonEncode(loginResponse), 200);
        if (requests == 2) {
          return http.Response.bytes(
            Uint8List.fromList([0xff, 0xd8, 0xff, 0xd9]),
            200,
            headers: {'content-type': 'image/jpeg'},
          );
        }
        return http.Response(jsonEncode({'detail': 'Employee already registered'}), 400);
      }),
    );
    final repository = ApiAuthRepository(apiService: service);
    addTearDown(repository.close);

    final result = await repository.authenticate(
      employeeId: '103227',
      password: 'pass-for-test',
    );

    expect(result['success'], isTrue);
    expect(requests, 3);
  });

  test('AuthProvider exposes name, ERP number, image URL and token from map', () async {
    final repository = _FakeAuthRepository(response: loginResponse);
    final auth = AuthProvider(repository: repository);
    addTearDown(auth.dispose);

    auth.setEmployeeCode('103227');
    auth.setPassword('pass-for-test');

    expect(await auth.login(), isTrue);
    expect(auth.isAuthenticated, isTrue);
    expect(auth.employeeCode, '103227');
    expect(auth.employeeName, 'Test Employee');
    expect(auth.employeeImageUrl, 'https://images.example.test/employee.jpg');
    expect(auth.authToken, 'test-jwt');

    await auth.logout();
    expect(auth.authToken, isEmpty);
    expect(auth.employeeImageUrl, isEmpty);
  });

  test('session is restored after provider recreation and removed on logout', () async {
    final firstAuth = AuthProvider(
      repository: _FakeAuthRepository(response: loginResponse),
    );
    firstAuth.setEmployeeCode('103227');
    firstAuth.setPassword('pass-for-test');
    expect(await firstAuth.login(), isTrue);
    firstAuth.dispose();

    final restoredAuth = AuthProvider(
      repository: _FakeAuthRepository(response: loginResponse),
    );
    await restoredAuth.restoreSession();
    expect(restoredAuth.isAuthenticated, isTrue);
    expect(restoredAuth.employeeCode, '103227');
    expect(restoredAuth.employeeName, 'Test Employee');
    expect(restoredAuth.authToken, 'test-jwt');

    await restoredAuth.logout();
    final afterLogout = AuthProvider(
      repository: _FakeAuthRepository(response: loginResponse),
    );
    await afterLogout.restoreSession();
    expect(afterLogout.isAuthenticated, isFalse);

    restoredAuth.dispose();
    afterLogout.dispose();
  });
}

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository({required this.response});

  final Map<String, dynamic> response;

  @override
  Future<Map<String, dynamic>> authenticate({
    required String employeeId,
    required String password,
  }) async => response;

  @override
  void close() {}
}
