import 'package:flutter/foundation.dart';

import '../services/api_service.dart';

class OfficialVisitProvider extends ChangeNotifier {
  OfficialVisitProvider({required String authToken})
    : _apiService = ApiService(bearerToken: authToken);

  final ApiService _apiService;
  List<Map<String, dynamic>> _history = const [];
  bool _isLoading = false;
  String? _error;

  List<Map<String, dynamic>> get history => _history;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<bool> loadHistory() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _history = await _apiService.getOfficialVisitHistory();
      return true;
    } on ApiException catch (error) {
      _error = error.message;
    } catch (_) {
      _error = 'Could not load official visit history.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
    return false;
  }

  Future<Map<String, dynamic>> loadDetails(String visitId) =>
      _apiService.getOfficialVisitHistoryDetails(visitId);

  Future<Map<String, dynamic>> submit({
    required String reason,
    required String visitDetail,
    required String checkInTime,
    required String checkOutTime,
    required String latitude,
    required String longitude,
    required String address,
    required String filePath,
  }) => _apiService.applyOfficialVisit(
    reason: reason,
    visitDetail: visitDetail,
    checkInTime: checkInTime,
    checkOutTime: checkOutTime,
    latitude: latitude,
    longitude: longitude,
    address: address,
    filePath: filePath,
  );

  @override
  void dispose() {
    _apiService.close();
    super.dispose();
  }
}
