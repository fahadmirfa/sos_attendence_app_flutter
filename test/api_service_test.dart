import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sos_attendence_app/services/api_service.dart';
import 'package:sos_attendence_app/services/api_config.dart';
import 'package:camera/camera.dart';

/*
 * Is function ka maqsad API configuration aur request behavior ke tests chalana hai.
 */
void main() {
  /*
   * Yeh test check karta hai ke development mein default server URL same rahe.
   */
  test('development API configuration preserves the existing backend URL', () {
    expect(
      ApiConfig.resolveBaseUrl('development', ''),
      'http://sosbusinessanalysis.com:8000',
    );
  });

  /*
   * Yeh test confirm karta hai ke production API URL HTTPS hona zaroori hai.
   */
  test('production API configuration requires HTTPS', () {
    expect(
      () => ApiConfig.resolveBaseUrl('production', 'http://api.example.test'),
      throwsA(isA<StateError>()),
    );
    expect(
      ApiConfig.resolveBaseUrl('production', 'https://api.example.test/'),
      'https://api.example.test',
    );
  });

  late Directory tempDirectory;
  late List<XFile> images;

  /*
   * Yeh setup har HTTP test ke liye isolated mock server tayar karta hai.
   */
  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp('face_api_test_');
    images = [];
    for (var i = 0; i < 5; i++) {
      final file = File('${tempDirectory.path}/frame_$i.jpg');
      await file.writeAsBytes([0xFF, 0xD8, i, 0xFF, 0xD9]);
      images.add(XFile(file.path));
    }
  });

  /*
   * Yeh cleanup har test ke baad mock server band karta hai.
   */
  tearDown(() async {
    await tempDirectory.delete(recursive: true);
  });

  /*
   * Yeh test existing endpoint par JPEG upload ka format verify karta hai.
   */
  test('uploads one JPEG part to the existing attendance endpoint', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/v1/attendance/verify');
      expect(request.url.queryParameters['employee_id'], 'EMP005');
      expect(
        request.headers['content-type'],
        startsWith('multipart/form-data'),
      );
      final body = latin1.decode(request.bodyBytes);
      expect(RegExp(r'name="images"').allMatches(body), hasLength(1));
      expect(
        RegExp(
          r'content-type: image/jpeg',
          caseSensitive: false,
        ).allMatches(body),
        hasLength(1),
      );
      return http.Response(
        jsonEncode({'verified': false, 'frame_results': []}),
        200,
      );
    });
    final service = ApiService(client: client);
    addTearDown(service.close);

    final result = await service.verifyAttendance(
      employeeId: 'EMP005',
      image: images.first,
    );

    expect(result['verified'], isFalse);
  });

  /*
   * Yeh test verify karta hai ke configured token request header mein jata hai.
   */
  test('attaches configured bearer token to attendance requests', () async {
    final client = MockClient((request) async {
      expect(request.headers['authorization'], 'Bearer test-token');
      return http.Response(
        jsonEncode({'verified': false, 'frame_results': []}),
        200,
      );
    });
    final service = ApiService(client: client, bearerToken: 'test-token');
    addTearDown(service.close);

    await service.verifyAttendance(employeeId: 'EMP005', image: images.first);
  });

  /*
   * Yeh test face enrollment ka endpoint aur multipart fields verify karta hai.
   */
  test(
    'enrolls face with confirmed endpoint query and multipart contract',
    () async {
      final imageBytes = Uint8List.fromList([0xff, 0xd8, 0xff, 0xd9]);
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/v1/employees/register');
        expect(request.url.queryParameters, {'employee_id': 'EMP081'});
        expect(
          request.headers['content-type'],
          startsWith('multipart/form-data'),
        );
        final body = latin1.decode(request.bodyBytes);
        expect(RegExp(r'name="image"').allMatches(body), hasLength(1));
        expect(body, contains('filename="selfie.jpg"'));
        expect(body.toLowerCase(), contains('content-type: image/jpeg'));
        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'Employee registered successfully',
            'employee_id': 'EMP081',
          }),
          200,
        );
      });
      final service = ApiService(
        client: client,
        bearerToken: 'test-enrollment-token',
      );
      addTearDown(service.close);

      final response = await service.registerEmployeeFace(
        employeeId: 'EMP081',
        imageBytes: imageBytes,
        filename: 'selfie.jpg',
      );

      expect(response['success'], isTrue);
      expect(response['employee_id'], 'EMP081');
    },
  );

  /*
   * Yeh test duplicate enrollment par backend error message check karta hai.
   */
  test('surfaces backend duplicate face registration response', () async {
    final service = ApiService(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({'detail': 'Employee already registered'}),
          400,
        ),
      ),
    );
    addTearDown(service.close);

    await expectLater(
      service.registerEmployeeFace(
        employeeId: 'EMP081',
        imageBytes: Uint8List.fromList([0xff, 0xd8, 0xff]),
        filename: 'face.jpg',
      ),
      throwsA(
        isA<ApiException>()
            .having((error) => error.statusCode, 'status', 400)
            .having(
              (error) => error.message,
              'message',
              contains('already registered'),
            ),
      ),
    );
  });

  /*
   * Yeh test unsupported image bytes ko reject karne ka behavior check karta hai.
   */
  test('rejects a selected file whose bytes are not JPEG or PNG', () async {
    final service = ApiService(
      client: MockClient((_) async => fail('Request should not be sent')),
    );
    addTearDown(service.close);

    await expectLater(
      service.registerEmployeeFace(
        employeeId: 'EMP081',
        imageBytes: Uint8List.fromList([1, 2, 3]),
        filename: 'face.jpg',
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  /*
   * Yeh test default verification attempt limit ko verify karta hai.
   */
  test('attempt limit defaults to five', () {
    expect(ApiConfig.validatedMaxVerificationAttempts, 5);
  });

  for (final statusCode in [400, 500]) {
    /*
     * Yeh test har listed HTTP status ko API error ke taur par verify karta hai.
     */
    test('surfaces HTTP $statusCode errors distinctly', () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode({'detail': 'Backend rejected request'}),
          statusCode,
        ),
      );
      final service = ApiService(client: client);
      addTearDown(service.close);

      try {
        await service.verifyAttendance(
          employeeId: 'EMP005',
          image: images.first,
        );
        fail('Expected ApiException');
      } on ApiException catch (error) {
        expect(error.kind, ApiFailureKind.http);
        expect(error.statusCode, statusCode);
        expect(error.message, 'Backend rejected request');
      }
    });
  }

  /*
   * Yeh test invalid success response ko malformed response batata hai.
   */
  test('reports a malformed successful response', () async {
    final service = ApiService(
      client: MockClient((_) async => http.Response('not-json', 200)),
    );
    addTearDown(service.close);

    await expectLater(
      service.verifyAttendance(employeeId: 'EMP005', image: images.first),
      throwsA(
        isA<ApiException>().having(
          (error) => error.kind,
          'kind',
          ApiFailureKind.invalidResponse,
        ),
      ),
    );
  });

  /*
   * Yeh test network connection fail hone par sahi error check karta hai.
   */
  test('reports server connection failure', () async {
    final service = ApiService(
      client: MockClient((_) async => throw const SocketException('offline')),
    );
    addTearDown(service.close);

    await expectLater(
      service.verifyAttendance(employeeId: 'EMP005', image: images.first),
      throwsA(
        isA<ApiException>().having(
          (error) => error.kind,
          'kind',
          ApiFailureKind.connection,
        ),
      ),
    );
  });

  /*
   * Yeh test request timeout ko sahi failure type mein map karta hai.
   */
  test('reports request timeout', () async {
    final service = ApiService(
      requestTimeout: const Duration(milliseconds: 1),
      client: MockClient((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return http.Response('{"verified":false,"frame_results":[]}', 200);
      }),
    );
    addTearDown(service.close);

    await expectLater(
      service.verifyAttendance(employeeId: 'EMP005', image: images.first),
      throwsA(
        isA<ApiException>().having(
          (error) => error.kind,
          'kind',
          ApiFailureKind.timeout,
        ),
      ),
    );
    // Future.timeout does not cancel the mock transport. Let it complete
    // before tearDown removes the files being streamed as multipart parts.
    await Future<void>.delayed(const Duration(milliseconds: 30));
  });
}
