import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../services/api_service.dart';

class EditProfileImageProvider extends ChangeNotifier {
  EditProfileImageProvider({required String authToken})
    : _apiService = ApiService(bearerToken: authToken);

  final ApiService _apiService;
  PlatformFile? _selectedImage;
  bool _isPicking = false;
  bool _isUploading = false;
  String? _error;

  PlatformFile? get selectedImage => _selectedImage;
  bool get isPicking => _isPicking;
  bool get isUploading => _isUploading;
  String? get error => _error;

  Future<void> pickImage() async {
    if (_isPicking || _isUploading) return;
    _isPicking = true;
    _error = null;
    notifyListeners();
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
      );
      if (result == null || result.files.isEmpty) return;
      final image = result.files.single;
      if (image.path == null || image.path!.isEmpty) {
        _error = 'Could not access this image. Choose another image.';
        return;
      }
      _selectedImage = image;
    } catch (_) {
      _error = 'Could not open your photos. Please try again.';
    } finally {
      _isPicking = false;
      notifyListeners();
    }
  }

  Future<void> useCapturedImage(String imagePath) async {
    if (_isUploading) return;
    try {
      final file = File(imagePath);
      if (!await file.exists()) {
        _error = 'Could not access the captured photo. Please try again.';
      } else {
        _selectedImage = PlatformFile(
          path: imagePath,
          name: imagePath.split(Platform.pathSeparator).last,
          size: await file.length(),
        );
        _error = null;
      }
    } catch (_) {
      _error = 'Could not access the captured photo. Please try again.';
    }
    notifyListeners();
  }

  Future<String?> upload() async {
    if (_isUploading) return null;
    final imagePath = _selectedImage?.path;
    if (imagePath == null || imagePath.isEmpty) {
      _error = 'Choose an image before uploading.';
      notifyListeners();
      return null;
    }

    _isUploading = true;
    _error = null;
    notifyListeners();
    try {
      final response = await _apiService.updateProfileImage(imagePath);
      final data = response['data'];
      final imageUrl = data is Map<String, dynamic>
          ? data['image']?.toString().trim()
          : null;
      debugPrint('Profile image URL returned by API: $imageUrl');
      return imageUrl;
    } on ApiException catch (error) {
      _error = error.message;
    } catch (_) {
      _error = 'Profile image could not be updated. Please try again.';
    } finally {
      _isUploading = false;
      notifyListeners();
    }
    return null;
  }

  @override
  void dispose() {
    _apiService.close();
    super.dispose();
  }
}
