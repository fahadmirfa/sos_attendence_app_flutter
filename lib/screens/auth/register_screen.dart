import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../services/api_config.dart';
import '../../services/api_service.dart';
import '../../services/auth_repository.dart';
import '../../utils/app_colors.dart';

/*
 * Is screen ka maqsad employee account aur face enrollment register karna hai.
 */
class RegisterScreen extends StatefulWidget {
  /*
   * Is constructor ka maqsad registration screen widget banana hai.
   */
  const RegisterScreen({super.key});

  @override
  /*
   * Is function ka maqsad registration screen ka state object banana hai.
   */
  State<RegisterScreen> createState() => _RegisterScreenState();
}

/*
 * Is state class ka maqsad registration form, camera aur upload state sambhalna hai.
 */
class _RegisterScreenState extends State<RegisterScreen>
    with WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _employeeIdController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _apiService = ApiService();

  /*
   * Is getter ka maqsad active camera controller state se wapas dena hai.
   */
  CameraController? _cameraController;
  Uint8List? _imageBytes;
  String? _imageName;
  String? _statusMessage;
  String? _cameraError;
  bool _isCameraInitializing = false;
  bool _isCameraCapturing = false;
  bool _isSubmitting = false;
  bool _registrationSucceeded = false;

  @override
  /*
   * Is function ka maqsad lifecycle observer ko camera handling ke liye register karna hai.
   */
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  /*
   * Is function ka maqsad app background mein jane par camera release karna hai.
   */
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _releaseCamera();
    }
  }

  @override
  /*
   * Is function ka maqsad camera, controllers aur temporary data release karna hai.
   */
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final camera = _cameraController;
    _cameraController = null;
    if (camera != null) camera.dispose();
    _employeeIdController.dispose();
    _nameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _apiService.close();
    _imageBytes = null;
    super.dispose();
  }

  /*
   * Is function ka maqsad face photo lene ke liye available camera kholna hai.
   */
  Future<void> _openCamera() async {
    if (_isCameraInitializing || _isSubmitting || !mounted) return;
    setState(() {
      _isCameraInitializing = true;
      _cameraError = null;
      _statusMessage = null;
    });

    CameraController? camera;
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw StateError('No camera is available.');

      final selectedCamera = cameras.firstWhere(
        (item) => item.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      camera = CameraController(
        selectedCamera,
        ResolutionPreset.high,
        enableAudio: false,
      );
      _cameraController = camera;
      await camera.initialize();

      if (!mounted || _cameraController != camera) {
        await camera.dispose();
        return;
      }
      setState(() {
        _isCameraInitializing = false;
        _cameraError = null;
      });
    } catch (error) {
      if (camera != null && _cameraController == camera) {
        _cameraController = null;
        await camera.dispose();
      }
      if (mounted) {
        setState(() {
          _isCameraInitializing = false;
          _cameraError = 'Could not open the camera: $error';
        });
      }
    }
  }

  /*
   * Is function ka maqsad camera se face photo le kar memory mein rakhna hai.
   */
  Future<void> _captureFace() async {
    final camera = _cameraController;
    if (_isCameraCapturing ||
        camera == null ||
        !camera.value.isInitialized ||
        _isSubmitting) {
      return;
    }

    XFile? capturedImage;
    setState(() {
      _isCameraCapturing = true;
      _cameraError = null;
      _statusMessage = 'Capturing face image...';
    });
    try {
      capturedImage = await camera.takePicture();
      final bytes = await capturedImage.readAsBytes();
      if (bytes.isEmpty) throw StateError('The captured image is empty.');
      if (bytes.length > ApiConfig.maxEnrollmentImageBytes) {
        throw StateError('Image must be 5 MB or smaller.');
      }
      if (!mounted) return;
      setState(() {
        _imageBytes = bytes;
        _imageName = 'face_capture.jpg';
        _statusMessage = null;
      });
      await _releaseCamera();
    } catch (error) {
      if (mounted) {
        setState(() {
          _cameraError = error is CameraException
              ? 'Camera capture failed. Please try again.'
              : error.toString().replaceFirst('Bad state: ', '');
          _statusMessage = null;
        });
      }
    } finally {
      if (capturedImage != null) {
        try {
          final file = File(capturedImage.path);
          if (await file.exists()) await file.delete();
        } catch (_) {
          // The image bytes are already in memory; cleanup failure is nonfatal.
        }
      }
      if (mounted) setState(() => _isCameraCapturing = false);
    }
  }

  /*
   * Is function ka maqsad active camera ko safely band karna hai.
   */
  Future<void> _releaseCamera() async {
    final camera = _cameraController;
    _cameraController = null;
    if (mounted) {
      setState(() {
        _isCameraInitializing = false;
      });
    }
    if (camera != null) await camera.dispose();
  }

  /*
   * Is function ka maqsad purani face image hata kar camera dobara kholna hai.
   */
  Future<void> _retakeImage() async {
    setState(() {
      _imageBytes = null;
      _imageName = null;
      _cameraError = null;
    });
    await _openCamera();
  }

  /*
   * Is function ka maqsad selected face image ko registration form se hatana hai.
   */
  void _removeImage() {
    setState(() {
      _imageBytes = null;
      _imageName = null;
      _statusMessage = null;
    });
  }

  /*
   * Is function ka maqsad face enroll karke local employee account save karna hai.
   */
  Future<void> _register() async {
    if (_isSubmitting || _registrationSucceeded) return;
    if (!_formKey.currentState!.validate()) return;
    final selectedBytes = _imageBytes;
    final selectedName = _imageName;
    if (selectedBytes == null || selectedName == null) {
      setState(() => _statusMessage = 'Upload a face image to continue.');
      return;
    }

    final employeeId = _employeeIdController.text.trim();
    final employeeName = _nameController.text.trim();
    final password = _passwordController.text;
    final auth = context.read<AuthProvider>();

    setState(() {
      _isSubmitting = true;
      _statusMessage = 'Checking Employee ID...';
    });

    var faceEnrolled = false;
    try {
      if (await auth.hasLocalAccount(employeeId)) {
        setState(() {
          _statusMessage =
              'A local account already exists for this Employee ID.';
        });
        return;
      }

      setState(() => _statusMessage = 'Registering captured face image...');
      final response = await _apiService.registerEmployeeFace(
        employeeId: employeeId,
        imageBytes: selectedBytes,
        filename: selectedName,
      );
      faceEnrolled = response['success'] == true;

      // Account persistence is deliberately after successful face enrollment.
      await auth.createLocalAccount(
        employeeId: employeeId,
        name: employeeName,
        password: password,
      );

      auth.prepareLogin(employeeId);
      if (!mounted) return;
      setState(() {
        _registrationSucceeded = true;
        _statusMessage =
            'Face enrolled and local account created. You can log in now.';
      });
    } on DuplicateAccountException {
      if (mounted) {
        setState(() {
          _statusMessage =
              'A local account already exists for this Employee ID.';
        });
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _statusMessage = _apiErrorMessage(error));
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _statusMessage = faceEnrolled
              ? 'Face enrollment succeeded, but the local account could not be saved. Contact support before trying again.'
              : 'Registration could not be completed. Please try again.';
        });
      }
    } finally {
      // The selected bytes are memory-only; release them after every upload
      // attempt. The original gallery image is never deleted or modified.
      _imageBytes = null;
      _imageName = null;
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  /*
   * Is function ka maqsad API error ko registration ke liye readable banana hai.
   */
  String _apiErrorMessage(ApiException error) {
    final detail = error.message.toLowerCase();
    if (error.statusCode == 400 && detail.contains('already registered')) {
      return 'This Employee ID already has a registered face.';
    }
    if (error.statusCode == 400 && detail.contains('no face')) {
      return 'No face was found in that image. Choose a clear face photo.';
    }
    if (error.statusCode == 413) {
      return 'Image must be 5 MB or smaller.';
    }
    if (error.kind == ApiFailureKind.connection) {
      return 'Enrollment server is unavailable. Check your connection.';
    }
    if (error.kind == ApiFailureKind.timeout) {
      return 'Face enrollment timed out. Please try again.';
    }
    if (error.kind == ApiFailureKind.invalidResponse) {
      return 'Enrollment server returned an invalid response.';
    }
    return error.message;
  }

  InputDecoration _decoration(String label, IconData icon) => InputDecoration(
    labelText: label,
    prefixIcon: Icon(icon),
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide.none,
    ),
  );

  @override
  /*
   * Is function ka maqsad registration ya success view render karna hai.
   */
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Create Account'),
        backgroundColor: AppColors.background,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: _registrationSucceeded
                ? _buildSuccess()
                : Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Register employee account',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 23,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Create a local test account and enroll a face image.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 24),
                        TextFormField(
                          controller: _nameController,
                          textCapitalization: TextCapitalization.words,
                          enabled: !_isSubmitting,
                          decoration: _decoration(
                            'Full Name',
                            Icons.person_outline_rounded,
                          ),
                          validator: (value) => (value?.trim().isEmpty ?? true)
                              ? 'Full name is required.'
                              : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _employeeIdController,
                          textCapitalization: TextCapitalization.characters,
                          enabled: !_isSubmitting,
                          decoration: _decoration(
                            'Employee ID',
                            Icons.badge_outlined,
                          ),
                          validator: (value) {
                            final id = value?.trim() ?? '';
                            if (id.isEmpty) return 'Employee ID is required.';
                            if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(id)) {
                              return 'Use letters, numbers, hyphens, or underscores.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _passwordController,
                          enabled: !_isSubmitting,
                          obscureText: true,
                          decoration: _decoration(
                            'Password',
                            Icons.lock_outline,
                          ),
                          validator: (value) => (value ?? '').isEmpty
                              ? 'Password is required.'
                              : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _confirmPasswordController,
                          enabled: !_isSubmitting,
                          obscureText: true,
                          decoration: _decoration(
                            'Confirm Password',
                            Icons.lock_reset_outlined,
                          ),
                          validator: (value) {
                            if ((value ?? '').isEmpty) {
                              return 'Please confirm your password.';
                            }
                            if (value != _passwordController.text) {
                              return 'Passwords do not match.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 24),
                        _buildFaceImageSection(),
                        if (_cameraError != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _cameraError!,
                            style: TextStyle(
                              color: AppColors.danger,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        if (_statusMessage != null) ...[
                          const SizedBox(height: 16),
                          Text(
                            _statusMessage!,
                            style: TextStyle(
                              color:
                                  _statusMessage!.contains('Registering') ||
                                      _statusMessage!.contains('Checking') ||
                                      _statusMessage!.contains('Capturing')
                                  ? AppColors.textSecondary
                                  : AppColors.danger,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: ElevatedButton(
                            onPressed: _isSubmitting ? null : _register,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: _isSubmitting
                                ? const SizedBox(
                                    height: 22,
                                    width: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text('ENROLL FACE & CREATE ACCOUNT'),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  /*
   * Is function ka maqsad face photo capture aur preview controls dikhana hai.
   */
  Widget _buildFaceImageSection() {
    final bytes = _imageBytes;
    final camera = _cameraController;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Face Registration',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Capture a clear face photo with the camera (maximum 5 MB).',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 14),
          if (_isCameraInitializing)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            )
          else if (camera != null && camera.value.isInitialized)
            Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    height: 280,
                    width: double.infinity,
                    child: CameraPreview(camera),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isCameraCapturing ? null : _captureFace,
                    icon: _isCameraCapturing
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.camera_alt_outlined),
                    label: Text(
                      _isCameraCapturing ? 'Capturing...' : 'Capture Face',
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _isCameraCapturing ? null : _releaseCamera,
                  icon: const Icon(Icons.close),
                  label: const Text('Cancel Camera'),
                ),
              ],
            )
          else if (bytes == null)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _isSubmitting ? null : _openCamera,
                icon: const Icon(Icons.camera_alt_outlined),
                label: const Text('Open Camera'),
              ),
            )
          else ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(
                bytes,
                height: 220,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox(
                  height: 150,
                  child: Center(child: Text('Image preview unavailable')),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Captured face photo',
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isSubmitting ? null : _retakeImage,
                    icon: const Icon(Icons.change_circle_outlined),
                    label: const Text('Retake'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextButton.icon(
                    onPressed: _isSubmitting ? null : _removeImage,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Remove Image'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /*
   * Is function ka maqsad account register hone ke baad success message dikhana hai.
   */
  Widget _buildSuccess() {
    return Column(
      children: [
        const Icon(Icons.check_circle, color: AppColors.success, size: 72),
        const SizedBox(height: 16),
        const Text(
          'Registration successful',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 22,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _statusMessage ?? '',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Return to Login'),
          ),
        ),
      ],
    );
  }
}
