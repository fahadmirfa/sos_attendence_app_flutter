import 'package:flutter/foundation.dart';

import '../services/api_service.dart';

class NotificationsProvider extends ChangeNotifier {
  NotificationsProvider({required String authToken})
    : _apiService = ApiService(bearerToken: authToken);

  final ApiService _apiService;
  List<Map<String, dynamic>> _notifications = const [];
  bool _isLoading = false;
  String? _error;

  List<Map<String, dynamic>> get notifications => _notifications;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> load() async {
    if (_isLoading) return;
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _notifications = await _apiService.getNotificationsHistory();
    } on ApiException catch (error) {
      _error = error.message;
    } catch (_) {
      _error = 'Could not load notification history.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _apiService.close();
    super.dispose();
  }
}
