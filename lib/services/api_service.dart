import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:http_parser/http_parser.dart';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'api_config.dart';

/*
 * Is class ka maqsad backend se attendance aur face related requests handle karna hai.
 */
class ApiService {
  /*
   * Is constructor ka maqsad HTTP client aur request settings configure karna hai.
   */
  ApiService({
    http.Client? client,
    Duration requestTimeout = const Duration(seconds: 60),
    String? bearerToken,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _requestTimeout = requestTimeout,
       _bearerToken = bearerToken ?? ApiConfig.apiToken;

  http.Client _client;
  final bool _ownsClient;
  final Duration _requestTimeout;
  final String _bearerToken;

  /*
   * Is getter ka maqsad configured token ho to authorization header banana hai.
   */
  Map<String, String> get _authenticationHeaders => _bearerToken.isEmpty
      ? const <String, String>{}
      : <String, String>{'Authorization': 'Bearer $_bearerToken'};

  /*
   * Is function ka maqsad HTTP client ke resources band karna hai.
   */
  void close() => _client.close();

  /*
   * Is function ka maqsad health endpoint se backend connection check karna hai.
   */
  Future<bool> checkBackendConnection() async {
    try {
      final response = await _client
          .get(Uri.parse(ApiConfig.health), headers: _authenticationHeaders)
          .timeout(const Duration(seconds: 10));

      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Backend connection error: $e');
      return false;
    }
  }

  /*
   * Is function ka maqsad startup par backend connection ka natija log karna hai.
   */
  Future<void> testConnection() async {
    final result = await checkBackendConnection();

    if (result) {
      debugPrint('Backend Connected Successfully!');
    } else {
      debugPrint('Backend Connection Failed!');
    }
  }

  /*
   * Is function ka maqsad employee ki face image backend par enroll karna hai.
   */
  Future<Map<String, dynamic>> registerEmployeeFace({
    required String employeeId,
    required Uint8List imageBytes,
    required String filename,
  }) async {
    final normalizedId = employeeId.trim();
    if (normalizedId.isEmpty) {
      throw ArgumentError('Employee ID is required.');
    }
    if (imageBytes.isEmpty ||
        imageBytes.length > ApiConfig.maxEnrollmentImageBytes) {
      throw ArgumentError('Select an image no larger than 5 MB.');
    }

    final String subtype;
    if (imageBytes.length >= 3 &&
        imageBytes[0] == 0xff &&
        imageBytes[1] == 0xd8 &&
        imageBytes[2] == 0xff) {
      subtype = 'jpeg';
    } else if (imageBytes.length >= 8 &&
        imageBytes[0] == 0x89 &&
        imageBytes[1] == 0x50 &&
        imageBytes[2] == 0x4e &&
        imageBytes[3] == 0x47 &&
        imageBytes[4] == 0x0d &&
        imageBytes[5] == 0x0a &&
        imageBytes[6] == 0x1a &&
        imageBytes[7] == 0x0a) {
      subtype = 'png';
    } else {
      throw ArgumentError('Select a valid JPG, JPEG, or PNG image.');
    }

    final uri = Uri.parse(
      ApiConfig.employeeRegistration,
    ).replace(queryParameters: {'employee_id': normalizedId});
    final request = http.MultipartRequest('POST', uri)
      ..headers.addAll(_authenticationHeaders)
      ..files.add(
        http.MultipartFile.fromBytes(
          'image',
          imageBytes,
          filename: filename,
          contentType: MediaType('image', subtype),
        ),
      );

    late final http.Response response;
    try {
      final streamedResponse = await _client
          .send(request)
          .timeout(_requestTimeout);
      response = await http.Response.fromStream(
        streamedResponse,
      ).timeout(_requestTimeout);
    } on TimeoutException {
      _client.close();
      if (_ownsClient) _client = http.Client();
      throw const ApiException(
        'Face enrollment request timed out. Please try again.',
        kind: ApiFailureKind.timeout,
      );
    } on SocketException catch (error) {
      throw ApiException(
        'Could not connect to the enrollment server: ${error.message}',
        kind: ApiFailureKind.connection,
      );
    } on http.ClientException catch (error) {
      throw ApiException(
        'Could not connect to the enrollment server: ${error.message}',
        kind: ApiFailureKind.connection,
      );
    }

    Map<String, dynamic> responseData;
    try {
      final decoded = jsonDecode(response.body);
      responseData = decoded is Map<String, dynamic>
          ? decoded
          : <String, dynamic>{};
    } on FormatException {
      responseData = <String, dynamic>{};
    }

    if (response.statusCode != 200) {
      final detail = responseData['detail'] ?? responseData['message'];
      throw ApiException(
        detail?.toString() ??
            'Enrollment server returned HTTP ${response.statusCode}.',
        kind: ApiFailureKind.http,
        statusCode: response.statusCode,
      );
    }

    if (responseData['success'] is! bool ||
        responseData['success'] != true ||
        responseData['employee_id'] != normalizedId ||
        responseData['message'] is! String) {
      throw const ApiException(
        'Enrollment server returned an invalid response.',
        kind: ApiFailureKind.invalidResponse,
      );
    }

    return responseData;
  }

  // Upload exactly one image to the existing attendance verification route.
  /*
   * Is function ka maqsad QR aur face data ke zariye attendance verify karna hai.
   */
  Future<Map<String, dynamic>> verifyAttendance({
    required String employeeId,
    required XFile image,
  }) async {
    final uri = Uri.parse(
      ApiConfig.attendanceVerify,
    ).replace(queryParameters: {'employee_id': employeeId});

    final request = http.MultipartRequest('POST', uri);
    request.headers.addAll(_authenticationHeaders);

    request.files.add(
      await http.MultipartFile.fromPath(
        'images',
        image.path,
        contentType: MediaType('image', 'jpeg'),
      ),
    );

    late final http.Response response;
    try {
      final streamedResponse = await _client
          .send(request)
          .timeout(_requestTimeout);
      response = await http.Response.fromStream(
        streamedResponse,
      ).timeout(_requestTimeout);
    } on TimeoutException {
      _client.close();
      if (_ownsClient) _client = http.Client();
      throw const ApiException(
        'Verification request timed out. Please try again.',
        kind: ApiFailureKind.timeout,
      );
    } on SocketException catch (error) {
      throw ApiException(
        'Could not connect to the verification server: ${error.message}',
        kind: ApiFailureKind.connection,
      );
    } on http.ClientException catch (error) {
      throw ApiException(
        'Could not connect to the verification server: ${error.message}',
        kind: ApiFailureKind.connection,
      );
    }

    Map<String, dynamic> responseData;
    var validJson = true;
    try {
      final decoded = jsonDecode(response.body);
      responseData = decoded is Map<String, dynamic>
          ? decoded
          : <String, dynamic>{};
    } on FormatException {
      responseData = <String, dynamic>{};
      validJson = false;
    }

    if (response.statusCode != 200) {
      final detail = responseData['detail'] ?? responseData['message'];
      throw ApiException(
        detail?.toString() ??
            'Verification server returned HTTP ${response.statusCode}.',
        kind: ApiFailureKind.http,
        statusCode: response.statusCode,
      );
    }

    if (!validJson) {
      throw ApiException(
        'Verification server returned invalid JSON.',
        kind: ApiFailureKind.invalidResponse,
        statusCode: response.statusCode,
      );
    }

    if (responseData['verified'] is! bool ||
        responseData['frame_results'] is! List) {
      throw ApiException(
        'Verification server response is missing required result fields.',
        kind: ApiFailureKind.invalidResponse,
        statusCode: response.statusCode,
      );
    }

    return responseData;
  }
}

/*
 * Is enum ka maqsad API failure ko uski qisam ke mutabiq pehchan dena hai.
 */
enum ApiFailureKind { timeout, connection, http, invalidResponse }

/*
 * Is class ka maqsad API error ka message, type aur status code rakhna hai.
 */
class ApiException implements Exception {
  const ApiException(this.message, {required this.kind, this.statusCode});

  final String message;
  final ApiFailureKind kind;
  final int? statusCode;

  @override
  /*
   * Is function ka maqsad API error ko seedha readable text mein dena hai.
   */
  String toString() => message;
}
