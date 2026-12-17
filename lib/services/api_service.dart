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

  // PHP login returns a plain JSON map; no response model class is needed.
  Future<Map<String, dynamic>> loginEmployee({
    required String erpNumber,
    required String password,
  }) async {
    final requestBody = <String, String>{
      'erp_number': erpNumber.trim(),
      'password': password,
      'token': ApiConfig.loginRequestToken,
    };

    late final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse(ApiConfig.loginApiUrl),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(requestBody),
          )
          .timeout(_requestTimeout);
    } on TimeoutException {
      _resetOwnedClientAfterTimeout();
      throw const ApiException(
        'Login request timed out. Please try again.',
        kind: ApiFailureKind.timeout,
      );
    } on SocketException catch (error) {
      throw ApiException(
        'Could not connect to the login server: ${error.message}',
        kind: ApiFailureKind.connection,
      );
    } on http.ClientException catch (error) {
      throw ApiException(
        'Could not connect to the login server: ${error.message}',
        kind: ApiFailureKind.connection,
      );
    }

    final responseData = _decodeJsonMap(response.body);
    if (response.statusCode != 200 || responseData == null) {
      throw ApiException(
        responseData?['message']?.toString() ??
            'Login server returned HTTP ${response.statusCode}.',
        kind: responseData == null
            ? ApiFailureKind.invalidResponse
            : ApiFailureKind.http,
        statusCode: response.statusCode,
      );
    }
    if (responseData['success'] != true) {
      throw ApiException(
        responseData['message']?.toString() ?? 'Login failed.',
        kind: ApiFailureKind.http,
        statusCode: response.statusCode,
      );
    }

    return responseData;
  }

  Future<Map<String, dynamic>> getCompanyOffice({
    required String qrId,
    required String bearerToken,
  }) async {
    final normalizedQrId = qrId.trim();
    final token = bearerToken.trim();
    final uri = Uri.tryParse(ApiConfig.companyOfficesApiUrl);
    if (normalizedQrId.isEmpty || token.isEmpty) {
      throw const ApiException(
        'The QR code or login authorization is missing.',
        kind: ApiFailureKind.invalidResponse,
      );
    }
    if (uri == null ||
        uri.host.isEmpty ||
        !{'http', 'https'}.contains(uri.scheme)) {
      throw const ApiException(
        'The office lookup URL is invalid.',
        kind: ApiFailureKind.invalidResponse,
      );
    }

    late final http.Response response;
    try {
      response = await _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'qr_id': normalizedQrId}),
          )
          .timeout(_requestTimeout);
    } on TimeoutException {
      _resetOwnedClientAfterTimeout();
      throw const ApiException(
        'Office lookup timed out. Please try again.',
        kind: ApiFailureKind.timeout,
      );
    } on SocketException catch (error) {
      throw ApiException(
        'Could not connect to the office server: ${error.message}',
        kind: ApiFailureKind.connection,
      );
    } on http.ClientException catch (error) {
      throw ApiException(
        'Could not connect to the office server: ${error.message}',
        kind: ApiFailureKind.connection,
      );
    }

    final responseData = _decodeJsonMap(response.body);
    if (response.statusCode != 200 || responseData == null) {
      throw ApiException(
        responseData?['message']?.toString() ??
            'Office server returned HTTP ${response.statusCode}.',
        kind: responseData == null
            ? ApiFailureKind.invalidResponse
            : ApiFailureKind.http,
        statusCode: response.statusCode,
      );
    }

    final office = responseData['data'];
    if (responseData['success'] != true || office is! Map<String, dynamic>) {
      throw ApiException(
        responseData['message']?.toString() ??
            'No office was found for this QR code.',
        kind: ApiFailureKind.http,
        statusCode: response.statusCode,
      );
    }
    return responseData;
  }

  Future<List<Map<String, dynamic>>> getAttendanceHistory({
    required int limit,
    required int days,
    required String sorting,
    required String bearerToken,
  }) async {
    final token = bearerToken.trim();
    final normalizedSorting = sorting.trim().toLowerCase();
    final uri = Uri.tryParse(ApiConfig.attendanceHistoryApiUrl);
    if (token.isEmpty ||
        limit < 1 ||
        days < 1 ||
        !{'asc', 'desc'}.contains(normalizedSorting)) {
      throw const ApiException(
        'Attendance history filters or login authorization are invalid.',
        kind: ApiFailureKind.invalidResponse,
      );
    }
    if (uri == null ||
        uri.host.isEmpty ||
        !{'http', 'https'}.contains(uri.scheme)) {
      throw const ApiException(
        'The attendance history API URL is invalid.',
        kind: ApiFailureKind.invalidResponse,
      );
    }

    late final http.Response response;
    try {
      response = await _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'limit': limit.toString(),
              'sorting': normalizedSorting,
            }),
          )
          .timeout(_requestTimeout);
    } on TimeoutException {
      _resetOwnedClientAfterTimeout();
      throw const ApiException(
        'Attendance history request timed out. Please try again.',
        kind: ApiFailureKind.timeout,
      );
    } on SocketException catch (error) {
      throw ApiException(
        'Could not connect to the attendance server: ${error.message}',
        kind: ApiFailureKind.connection,
      );
    } on http.ClientException catch (error) {
      throw ApiException(
        'Could not connect to the attendance server: ${error.message}',
        kind: ApiFailureKind.connection,
      );
    }

    final responseData = _decodeJsonMap(response.body);
    final apiErrorMessage =
        _messageFromApiResponse(responseData) ??
        _plainApiErrorMessage(response.body);
    if (response.statusCode != 200 || responseData == null) {
      throw ApiException(
        apiErrorMessage ??
            'Attendance history server returned HTTP ${response.statusCode}.',
        kind: responseData == null
            ? ApiFailureKind.invalidResponse
            : ApiFailureKind.http,
        statusCode: response.statusCode,
      );
    }

    final rawRecords = responseData['data'];
    if (responseData['success'] != true || rawRecords is! List) {
      throw ApiException(
        apiErrorMessage ?? 'Could not load attendance history.',
        kind: ApiFailureKind.http,
        statusCode: response.statusCode,
      );
    }

    return rawRecords
        .whereType<Map>()
        .map((record) => Map<String, dynamic>.from(record))
        .toList(growable: false);
  }

  Future<Map<String, dynamic>> applyOfficialVisit({
    required String reason,
    required String visitDetail,
    required String checkInTime,
    required String checkOutTime,
    required String latitude,
    required String longitude,
    required String address,
    required String filePath,
  }) async {
    final uri = Uri.tryParse(ApiConfig.officialVisitApplyApiUrl);
    if (_bearerToken.trim().isEmpty || uri == null || uri.host.isEmpty) {
      throw const ApiException(
        'Official visit details or login authorization are missing.',
        kind: ApiFailureKind.invalidResponse,
      );
    }
    final request = http.MultipartRequest('POST', uri)
      ..headers['Authorization'] = 'Bearer ${_bearerToken.trim()}'
      ..fields.addAll({
        'reason': reason,
        'visit_detail': visitDetail,
        'checkin_time': checkInTime,
        'checkout_time': checkOutTime,
        'latitude': latitude,
        'longitude': longitude,
        'address': address,
      });
    if (filePath.trim().isNotEmpty) {
      request.files.add(await http.MultipartFile.fromPath('file', filePath));
    }
    late final http.Response response;
    try {
      final streamed = await _client.send(request).timeout(_requestTimeout);
      response = await http.Response.fromStream(
        streamed,
      ).timeout(_requestTimeout);
    } on TimeoutException {
      _resetOwnedClientAfterTimeout();
      throw const ApiException(
        'Official visit submission timed out.',
        kind: ApiFailureKind.timeout,
      );
    } on SocketException catch (error) {
      throw ApiException(
        'Could not connect to the official visit server: ${error.message}',
        kind: ApiFailureKind.connection,
      );
    } on http.ClientException catch (error) {
      throw ApiException(
        'Could not connect to the official visit server: ${error.message}',
        kind: ApiFailureKind.connection,
      );
    }
    final data = _decodeJsonMap(response.body);
    if (response.statusCode != 200 || data?['success'] != true) {
      throw ApiException(
        _messageFromApiResponse(data) ??
            'Official visit submission failed (HTTP ${response.statusCode}).',
        kind: ApiFailureKind.http,
        statusCode: response.statusCode,
      );
    }
    return data!;
  }

  Future<List<Map<String, dynamic>>> getNotificationsHistory() async {
    final uri = Uri.tryParse(ApiConfig.notificationsHistoryApiUrl);
    if (_bearerToken.trim().isEmpty || uri == null || uri.host.isEmpty) {
      throw const ApiException(
        'Login authorization or notifications history API URL is invalid.',
        kind: ApiFailureKind.invalidResponse,
      );
    }

    late final http.Response response;
    try {
      response = await _client
          .post(
            uri,
            headers: {'Authorization': 'Bearer ${_bearerToken.trim()}'},
          )
          .timeout(_requestTimeout);
    } on TimeoutException {
      _resetOwnedClientAfterTimeout();
      throw const ApiException(
        'Notifications history request timed out.',
        kind: ApiFailureKind.timeout,
      );
    } on SocketException catch (error) {
      throw ApiException(
        'Could not connect to the notifications server: ${error.message}',
        kind: ApiFailureKind.connection,
      );
    } on http.ClientException catch (error) {
      throw ApiException(
        'Could not connect to the notifications server: ${error.message}',
        kind: ApiFailureKind.connection,
      );
    }

    final data = _decodeJsonMap(response.body);
    if (response.statusCode != 200 || data?['success'] != true) {
      throw ApiException(
        _messageFromApiResponse(data) ??
            'Notifications history failed (HTTP ${response.statusCode}).',
        kind: ApiFailureKind.http,
        statusCode: response.statusCode,
      );
    }
    final records = data?['data'];
    if (records is! List) {
      throw const ApiException(
        'Notifications history response is invalid.',
        kind: ApiFailureKind.invalidResponse,
      );
    }
    return records
        .whereType<Map>()
        .map((record) => Map<String, dynamic>.from(record))
        .toList(growable: false);
  }

  Future<Map<String, dynamic>> updateProfileImage(String filePath) async {
    final uri = Uri.tryParse(ApiConfig.editProfileImageApiUrl);
    if (_bearerToken.trim().isEmpty || uri == null || uri.host.isEmpty) {
      throw const ApiException(
        'Login authorization or profile image API URL is invalid.',
        kind: ApiFailureKind.invalidResponse,
      );
    }
    if (filePath.trim().isEmpty) {
      throw const ApiException(
        'Choose an image before uploading.',
        kind: ApiFailureKind.invalidResponse,
      );
    }

    final request = http.MultipartRequest('POST', uri)
      ..headers['Authorization'] = 'Bearer ${_bearerToken.trim()}'
      ..files.add(await http.MultipartFile.fromPath('image', filePath));

    late final http.Response response;
    try {
      final streamed = await _client.send(request).timeout(_requestTimeout);
      response = await http.Response.fromStream(
        streamed,
      ).timeout(_requestTimeout);
    } on TimeoutException {
      _resetOwnedClientAfterTimeout();
      throw const ApiException(
        'Profile image upload timed out.',
        kind: ApiFailureKind.timeout,
      );
    } on SocketException catch (error) {
      throw ApiException(
        'Could not connect to the profile server: ${error.message}',
        kind: ApiFailureKind.connection,
      );
    } on http.ClientException catch (error) {
      throw ApiException(
        'Could not connect to the profile server: ${error.message}',
        kind: ApiFailureKind.connection,
      );
    }

    final data = _decodeJsonMap(response.body);
    if (response.statusCode != 200 || data?['success'] != true) {
      throw ApiException(
        _messageFromApiResponse(data) ??
            'Profile image update failed (HTTP ${response.statusCode}).',
        kind: ApiFailureKind.http,
        statusCode: response.statusCode,
      );
    }
    final payload = data?['data'];
    if (payload is! Map<String, dynamic> ||
        payload['image']?.toString().trim().isNotEmpty != true) {
      throw const ApiException(
        'Profile image response is missing the image URL.',
        kind: ApiFailureKind.invalidResponse,
      );
    }
    return data!;
  }

  Future<List<Map<String, dynamic>>> getOfficialVisitHistory() async {
    final data = await _postOfficialVisitJson(
      ApiConfig.officialVisitHistoryApiUrl,
      const {},
    );
    final records = data['data'];
    if (records is! List) {
      throw const ApiException(
        'Official visit history response is invalid.',
        kind: ApiFailureKind.invalidResponse,
      );
    }
    return records
        .whereType<Map>()
        .map((record) => Map<String, dynamic>.from(record))
        .toList(growable: false);
  }

  Future<Map<String, dynamic>> getOfficialVisitHistoryDetails(String visitId) {
    if (visitId.trim().isEmpty) {
      throw const ApiException(
        'Visit ID is required.',
        kind: ApiFailureKind.invalidResponse,
      );
    }
    return _postOfficialVisitJson(ApiConfig.officialVisitHistoryDetailsApiUrl, {
      'visit_id': visitId,
    });
  }

  Future<Map<String, dynamic>> _postOfficialVisitJson(
    String url,
    Map<String, String> payload,
  ) async {
    final uri = Uri.tryParse(url);
    if (_bearerToken.trim().isEmpty || uri == null || uri.host.isEmpty) {
      throw const ApiException(
        'Login authorization or official visit API URL is invalid.',
        kind: ApiFailureKind.invalidResponse,
      );
    }
    late final http.Response response;
    try {
      response = await _client
          .post(
            uri,
            headers: {
              'Authorization': 'Bearer ${_bearerToken.trim()}',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(payload),
          )
          .timeout(_requestTimeout);
    } on TimeoutException {
      _resetOwnedClientAfterTimeout();
      throw const ApiException(
        'Official visit history request timed out.',
        kind: ApiFailureKind.timeout,
      );
    } on SocketException catch (error) {
      throw ApiException(
        'Could not connect to the official visit server: ${error.message}',
        kind: ApiFailureKind.connection,
      );
    } on http.ClientException catch (error) {
      throw ApiException(
        'Could not connect to the official visit server: ${error.message}',
        kind: ApiFailureKind.connection,
      );
    }
    final data = _decodeJsonMap(response.body);
    if (response.statusCode != 200 || data?['success'] != true) {
      throw ApiException(
        _messageFromApiResponse(data) ??
            'Official visit history failed (HTTP ${response.statusCode}).',
        kind: ApiFailureKind.http,
        statusCode: response.statusCode,
      );
    }
    return data!;
  }

  Future<Map<String, dynamic>> checkAttendance({
    required Map<String, String> payload,
    required String bearerToken,
  }) async {
    final token = bearerToken.trim();
    final attendanceType = payload['attendance_type'];
    final prefix = attendanceType;
    final uri = Uri.tryParse(ApiConfig.checkAttendanceApiUrl);
    if (token.isEmpty ||
        !{'checkin', 'checkout'}.contains(attendanceType) ||
        payload['${prefix}_date']?.trim().isNotEmpty != true ||
        payload['${prefix}_time']?.trim().isNotEmpty != true) {
      throw const ApiException(
        'Attendance check details or login authorization are missing.',
        kind: ApiFailureKind.invalidResponse,
      );
    }
    if (uri == null ||
        uri.host.isEmpty ||
        !{'http', 'https'}.contains(uri.scheme)) {
      throw const ApiException(
        'The attendance check API URL is invalid.',
        kind: ApiFailureKind.invalidResponse,
      );
    }

    late final http.Response response;
    try {
      response = await _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(payload),
          )
          .timeout(_requestTimeout);
    } on TimeoutException {
      _resetOwnedClientAfterTimeout();
      throw const ApiException(
        'Attendance check timed out. Please try again.',
        kind: ApiFailureKind.timeout,
      );
    } on SocketException catch (error) {
      throw ApiException(
        'Could not connect to the attendance server: ${error.message}',
        kind: ApiFailureKind.connection,
      );
    } on http.ClientException catch (error) {
      throw ApiException(
        'Could not connect to the attendance server: ${error.message}',
        kind: ApiFailureKind.connection,
      );
    }

    final responseData = _decodeJsonMap(response.body);
    final apiErrorMessage =
        _messageFromApiResponse(responseData) ??
        _plainApiErrorMessage(response.body);
    if (response.statusCode != 200 || responseData == null) {
      throw ApiException(
        apiErrorMessage ??
            'Attendance server returned HTTP ${response.statusCode}.',
        kind: responseData == null
            ? ApiFailureKind.invalidResponse
            : ApiFailureKind.http,
        statusCode: response.statusCode,
      );
    }
    if (responseData['success'] != true) {
      throw ApiException(
        apiErrorMessage ?? 'Attendance is not allowed at this time.',
        kind: ApiFailureKind.http,
        statusCode: response.statusCode,
      );
    }
    return responseData;
  }

  Future<Map<String, dynamic>> markAttendance({
    required Map<String, String> payload,
    required String bearerToken,
  }) async {
    final token = bearerToken.trim();
    final uri = Uri.tryParse(ApiConfig.markAttendanceApiUrl);
    if (token.isEmpty ||
        payload['branch_id']?.trim().isNotEmpty != true ||
        !{'checkin', 'checkout'}.contains(payload['attendance_type'])) {
      throw const ApiException(
        'Attendance details or login authorization are missing.',
        kind: ApiFailureKind.invalidResponse,
      );
    }
    if (uri == null ||
        uri.host.isEmpty ||
        !{'http', 'https'}.contains(uri.scheme)) {
      throw const ApiException(
        'The attendance API URL is invalid.',
        kind: ApiFailureKind.invalidResponse,
      );
    }

    late final http.Response response;
    try {
      response = await _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(payload),
          )
          .timeout(_requestTimeout);
    } on TimeoutException {
      _resetOwnedClientAfterTimeout();
      throw const ApiException(
        'Attendance request timed out. Please try again.',
        kind: ApiFailureKind.timeout,
      );
    } on SocketException catch (error) {
      throw ApiException(
        'Could not connect to the attendance server: ${error.message}',
        kind: ApiFailureKind.connection,
      );
    } on http.ClientException catch (error) {
      throw ApiException(
        'Could not connect to the attendance server: ${error.message}',
        kind: ApiFailureKind.connection,
      );
    }

    final responseData = _decodeJsonMap(response.body);
    final apiErrorMessage =
        _messageFromApiResponse(responseData) ??
        _plainApiErrorMessage(response.body);
    if (response.statusCode != 200 || responseData == null) {
      throw ApiException(
        apiErrorMessage ??
            'Attendance server returned HTTP ${response.statusCode}.',
        kind: responseData == null
            ? ApiFailureKind.invalidResponse
            : ApiFailureKind.http,
        statusCode: response.statusCode,
      );
    }
    if (responseData['success'] != true) {
      throw ApiException(
        apiErrorMessage ?? 'Attendance could not be recorded.',
        kind: ApiFailureKind.http,
        statusCode: response.statusCode,
      );
    }
    return responseData;
  }

  // Download the API-provided profile photo for the existing Python enrollment route.
  Future<Uint8List> downloadProfileImage(String imageUrl) async {
    final uri = Uri.tryParse(imageUrl.trim());
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw const ApiException(
        'The employee profile image URL is invalid or insecure.',
        kind: ApiFailureKind.invalidResponse,
      );
    }

    final request = http.Request('GET', uri);
    try {
      final streamedResponse = await _client
          .send(request)
          .timeout(_requestTimeout);
      if (streamedResponse.statusCode != 200) {
        throw ApiException(
          'Profile image server returned HTTP ${streamedResponse.statusCode}.',
          kind: ApiFailureKind.http,
          statusCode: streamedResponse.statusCode,
        );
      }

      final contentType = (streamedResponse.headers['content-type'] ?? '')
          .split(';')
          .first
          .trim()
          .toLowerCase();
      if (contentType != 'image/jpeg' && contentType != 'image/png') {
        throw const ApiException(
          'Employee profile image must be JPEG or PNG.',
          kind: ApiFailureKind.invalidResponse,
        );
      }
      final contentLength = streamedResponse.contentLength;
      if (contentLength != null &&
          contentLength > ApiConfig.maxEnrollmentImageBytes) {
        throw const ApiException(
          'Employee profile image exceeds the 5 MB limit.',
          kind: ApiFailureKind.invalidResponse,
        );
      }

      final bytes = BytesBuilder(copy: false);
      var totalBytes = 0;
      await for (final chunk in streamedResponse.stream.timeout(
        _requestTimeout,
      )) {
        totalBytes += chunk.length;
        if (totalBytes > ApiConfig.maxEnrollmentImageBytes) {
          throw const ApiException(
            'Employee profile image exceeds the 5 MB limit.',
            kind: ApiFailureKind.invalidResponse,
          );
        }
        bytes.add(chunk);
      }
      if (totalBytes == 0) {
        throw const ApiException(
          'Employee profile image is empty.',
          kind: ApiFailureKind.invalidResponse,
        );
      }
      return bytes.takeBytes();
    } on TimeoutException {
      _resetOwnedClientAfterTimeout();
      throw const ApiException(
        'Profile image download timed out. Please try again.',
        kind: ApiFailureKind.timeout,
      );
    } on SocketException catch (error) {
      throw ApiException(
        'Could not download the employee profile image: ${error.message}',
        kind: ApiFailureKind.connection,
      );
    } on http.ClientException catch (error) {
      throw ApiException(
        'Could not download the employee profile image: ${error.message}',
        kind: ApiFailureKind.connection,
      );
    }
  }

  void _resetOwnedClientAfterTimeout() {
    _client.close();
    if (_ownsClient) _client = http.Client();
  }

  Map<String, dynamic>? _decodeJsonMap(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  String? _messageFromApiResponse(Map<String, dynamic>? responseData) {
    if (responseData == null) return null;

    String? extractText(Object? value) {
      if (value is String && value.trim().isNotEmpty) return value.trim();
      if (value is List) {
        final messages = value.map(extractText).whereType<String>().toList();
        if (messages.isNotEmpty) return messages.join('\n');
      }
      if (value is Map) {
        final messages = value.values
            .map(extractText)
            .whereType<String>()
            .toList();
        if (messages.isNotEmpty) return messages.join('\n');
      }
      return null;
    }

    for (final key in ['message', 'error', 'detail', 'errors']) {
      final message = extractText(responseData[key]);
      if (message != null) return message;
    }
    return null;
  }

  String? _plainApiErrorMessage(String body) {
    final message = body.trim();
    if (message.isEmpty ||
        message.startsWith('<!DOCTYPE') ||
        message.startsWith('<html')) {
      return null;
    }
    return message;
  }

  /*
   * Is function ka maqsad employee ki face image backend par enroll karna hai.
   */
  Future<Map<String, dynamic>> registerEmployeeFace({
    required String employeeId,
    required Uint8List imageBytes,
    required String filename,
    bool replace = false,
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
    ).replace(
      queryParameters: {
        'employee_id': normalizedId,
        if (replace) 'replace': 'true',
      },
    );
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
      _resetOwnedClientAfterTimeout();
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
      _resetOwnedClientAfterTimeout();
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
