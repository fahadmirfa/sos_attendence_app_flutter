import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../../models/attendance_submission_result.dart';
import '../../models/face_frame_result.dart';
import '../../services/api_config.dart';
import '../../services/api_service.dart';
import '../../services/sequential_verification_runner.dart';

/*
 * Is screen ka maqsad live camera frames se employee identity verify karna hai.
 */
class FaceVerificationScreen extends StatefulWidget {
  final String employeeId;
  final String attendanceType;
  final String qrValue;
  final String branchId;
  final String authToken;
  final double currentLatitude;
  final double currentLongitude;
  final DateTime locationCapturedAt;

  /*
   * Is constructor ka maqsad employee aur QR attendance details receive karna hai.
   */
  const FaceVerificationScreen({
    super.key,
    required this.employeeId,
    required this.attendanceType,
    required this.qrValue,
    required this.branchId,
    required this.authToken,
    required this.currentLatitude,
    required this.currentLongitude,
    required this.locationCapturedAt,
  });

  @override
  /*
   * Is function ka maqsad verification screen ka state object banana hai.
   */
  State<FaceVerificationScreen> createState() => _FaceVerificationScreenState();
}

/*
 * Is state class ka maqsad camera frames aur verification flow manage karna hai.
 */
class _FaceVerificationScreenState extends State<FaceVerificationScreen> {
  CameraController? _cameraController;

  late final FaceDetector _faceDetector;

  final ApiService _apiService = ApiService();
  final SequentialVerificationRunner _verificationRunner =
      SequentialVerificationRunner();

  bool _isCameraInitialized = false;
  bool _isProcessing = false;
  bool _isCapturing = false;
  bool _requestInFlight = false;
  bool _verificationComplete = false;
  bool _attendanceSubmissionStarted = false;
  DateTime? _retryAfter;

  String? _errorMessage;

  Rect? _faceRect;
  Rect? _previousFaceRect;
  Size? _imageSize;

  int _stableFaceFrames = 0;

  String _statusMessage = 'Position your face inside the camera';

  String _liveProbability = '--%';
  String _spoofProbability = '--%';
  List<FaceFrameResult> _frameResults = const [];

  Color _boxColor = Colors.red;

  @override
  /*
   * Is function ka maqsad screen khulte hi camera initialization shuru karna hai.
   */
  void initState() {
    super.initState();

    _faceDetector = FaceDetector(
      options: FaceDetectorOptions(
        performanceMode: FaceDetectorMode.fast,
        enableLandmarks: false,
        enableContours: false,
        enableClassification: false,
      ),
    );

    _initializeCamera();
  }

  /*
   * Is function ka maqsad front camera ko prefer karke zaroorat par back camera
   * se frame stream tayar karna hai.
   */
  Future<void> _initializeCamera() async {
    try {
      final cameras = await availableCameras();

      if (cameras.isEmpty) {
        throw Exception('No camera found on this device.');
      }

      final frontCameras = cameras
          .where((camera) => camera.lensDirection == CameraLensDirection.front)
          .toList();
      final backCameras = cameras
          .where((camera) => camera.lensDirection == CameraLensDirection.back)
          .toList();
      final preferredCameras = [...frontCameras, ...backCameras];

      if (preferredCameras.isEmpty) {
        throw Exception('No front or back camera found on this device.');
      }

      Object? lastCameraError;

      for (final camera in preferredCameras) {
        final controller = CameraController(
          camera,
          ResolutionPreset.medium,
          enableAudio: false,
          imageFormatGroup: Platform.isAndroid
              ? ImageFormatGroup.nv21
              : ImageFormatGroup.bgra8888,
        );

        _cameraController = controller;

        try {
          await controller.initialize();

          if (!mounted) {
            await controller.dispose();
            return;
          }

          setState(() {
            _isCameraInitialized = true;
            _errorMessage = null;
          });

          await controller.startImageStream(_processCameraImage);
          return;
        } catch (error) {
          lastCameraError = error;
          if (identical(_cameraController, controller)) {
            _cameraController = null;
          }
          await controller.dispose();
        }
      }

      throw Exception(
        'Unable to start a front or back camera: $lastCameraError',
      );
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _errorMessage = error.toString();
      });
    }
  }

  /*
   * Is function ka maqsad incoming frame ko check karke stable face dhoondna hai.
   */
  Future<void> _processCameraImage(CameraImage image) async {
    if (_isProcessing ||
        _isCapturing ||
        _requestInFlight ||
        _verificationComplete ||
        !mounted) {
      return;
    }

    _isProcessing = true;

    bool shouldStartVerification = false;

    try {
      final controller = _cameraController;

      if (controller == null || !controller.value.isInitialized) return;

      final rotation = InputImageRotationValue.fromRawValue(
        controller.description.sensorOrientation,
      );

      if (rotation == null) return;

      final format = InputImageFormatValue.fromRawValue(image.format.raw);

      if (format == null) {
        debugPrint(
          'Camera stream failure: unsupported image format ${image.format.raw}',
        );
        return;
      }

      // Handle empty camera frames explicitly so a bad stream frame does not
      // throw before ML Kit can process subsequent frames.
      final bytes = image.planes.isEmpty ? null : image.planes.first.bytes;
      if (bytes == null || bytes.isEmpty) {
        debugPrint(
          'Camera stream failure: unsupported plane count ${image.planes.length}',
        );
        return;
      }

      final bytesPerRow = image.planes.isNotEmpty
          ? image.planes.first.bytesPerRow
          : image.width;

      final inputImage = InputImage.fromBytes(
        bytes: bytes,
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotation,
          format: format,
          bytesPerRow: bytesPerRow,
        ),
      );

      final faces = await _faceDetector.processImage(inputImage);

      if (!mounted) return;

      final isRotated =
          rotation == InputImageRotation.rotation90deg ||
          rotation == InputImageRotation.rotation270deg;

      final processedImageSize = isRotated
          ? Size(image.height.toDouble(), image.width.toDouble())
          : Size(image.width.toDouble(), image.height.toDouble());

      if (faces.isEmpty) {
        _stableFaceFrames = 0;
        _previousFaceRect = null;

        setState(() {
          _imageSize = processedImageSize;
          _faceRect = null;
          _boxColor = Colors.red;

          _statusMessage = 'No face detected';
        });

        return;
      }

      if (faces.length > 1) {
        _stableFaceFrames = 0;
        _previousFaceRect = null;

        setState(() {
          _imageSize = processedImageSize;
          _faceRect = null;
          _boxColor = Colors.red;
          _statusMessage = 'Only one face should be visible';
        });

        return;
      }

      final currentFace = faces.first.boundingBox;

      final isStable = _isFaceStable(currentFace, processedImageSize);

      if (isStable) {
        _stableFaceFrames++;
      } else {
        _stableFaceFrames = 0;
      }

      _previousFaceRect = currentFace;

      setState(() {
        _imageSize = processedImageSize;
        _faceRect = currentFace;
        _boxColor = Colors.red;

        if (_stableFaceFrames < 5) {
          _statusMessage = 'Keep your face steady...';
        } else {
          _statusMessage = 'Face detected. Starting verification...';
        }
      });

      if (_stableFaceFrames >= 5 &&
          !_isCapturing &&
          !_verificationComplete &&
          (_retryAfter == null || DateTime.now().isAfter(_retryAfter!))) {
        _isCapturing = true;
        shouldStartVerification = true;
      }
    } catch (error) {
      debugPrint('ML Kit face detection failure: $error');
    } finally {
      _isProcessing = false;
    }

    if (shouldStartVerification) {
      await _captureAndVerify();
    }
  }

  /*
   * Is function ka maqsad dekhna hai ke face frame mein stable position par hai.
   */
  bool _isFaceStable(Rect current, Size imageSize) {
    final previous = _previousFaceRect;

    if (previous == null) return false;

    final centerXDifference = (current.center.dx - previous.center.dx).abs();

    final centerYDifference = (current.center.dy - previous.center.dy).abs();

    final widthDifference =
        (current.width - previous.width).abs() / math.max(previous.width, 1);

    final heightDifference =
        (current.height - previous.height).abs() / math.max(previous.height, 1);

    return centerXDifference < imageSize.width * 0.04 &&
        centerYDifference < imageSize.height * 0.04 &&
        widthDifference < 0.15 &&
        heightDifference < 0.15;
  }

  /*
   * Is function ka maqsad image capture karke backend verification chalana hai.
   */
  Future<void> _captureAndVerify() async {
    final controller = _cameraController;
    final maxAttempts = ApiConfig.validatedMaxVerificationAttempts;

    if (!mounted || _requestInFlight) return;
    if (controller == null || !controller.value.isInitialized) {
      _isCapturing = false;
      return;
    }

    var verified = false;
    var attemptsExhausted = false;

    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }

      if (!mounted) return;

      setState(() {
        _statusMessage = 'Getting ready to verify your face...';
        _boxColor = Colors.orange;
        _frameResults = const [];
        _liveProbability = '--%';
        _spoofProbability = '--%';
      });

      final outcome = await _verificationRunner.run<XFile, bool>(
        maxAttempts: maxAttempts,
        isCancelled: () => !mounted,
        onAttempt: (attempt) {
          if (!mounted) return;
          setState(() {
            _statusMessage =
                'Capturing image... Attempt ${attempt} of ${maxAttempts}';
            _boxColor = Colors.orange;
          });
        },
        capture: (attempt) async {
          if (attempt > 1) {
            await Future<void>.delayed(const Duration(milliseconds: 350));
          }
          if (!mounted) {
            throw StateError('Verification screen was closed.');
          }

          XFile? image;
          for (var captureAttempt = 1; captureAttempt <= 3; captureAttempt++) {
            try {
              image = await controller.takePicture();
              if (!mounted) return image;
              final file = File(image.path);
              if (await file.exists() && await file.length() > 0) {
                return image;
              }
              await _deleteTemporaryImage(image);
              image = null;
            } catch (_) {
              if (image != null) {
                await _deleteTemporaryImage(image);
                image = null;
              }
              if (!mounted || captureAttempt == 3) rethrow;
            }
          }

          throw StateError('Could not capture a valid image.');
        },
        verify: (attempt, image) async {
          if (!mounted) return false;
          setState(() {
            _statusMessage =
                'Checking liveness and identity... Attempt ${attempt} of ${maxAttempts}';
          });

          _requestInFlight = true;
          try {
            final response = await _apiService.verifyAttendance(
              employeeId: widget.employeeId,
              image: image,
            );
            if (!mounted) return false;
            return _recordAttemptResponse(response, attempt, maxAttempts);
          } finally {
            _requestInFlight = false;
          }
        },
        cleanup: _deleteTemporaryImage,
        isVerified: (verified) => verified,
      );

      if (!mounted || outcome.cancelled) return;

      verified = outcome.verified;
      if (verified) {
        await _submitAttendance();
        return;
      }
      attemptsExhausted = !verified && outcome.attemptsUsed >= maxAttempts;
      if (attemptsExhausted) {
        setState(() {
          _verificationComplete = true;
          _boxColor = Colors.red;
          _statusMessage = 'Verification failed after ${maxAttempts} attempts.';
        });
        Navigator.of(context).pop(
          AttendanceSubmissionResult(
            isSuccess: false,
            title: 'Verification failed',
            message:
                'Face verification could not be completed after $maxAttempts attempts.',
          ),
        );
      }
    } catch (error) {
      debugPrint('Attendance verification error: $error');
      if (mounted) {
        setState(() {
          _boxColor = Colors.red;
          _statusMessage = _verificationErrorMessage(error);
        });
      }
    } finally {
      _requestInFlight = false;

      // Resume face detection for controlled retries after API/capture errors.
      if (mounted &&
          !verified &&
          !attemptsExhausted &&
          controller.value.isInitialized) {
        _retryAfter = DateTime.now().add(const Duration(seconds: 3));
        try {
          if (!controller.value.isStreamingImages) {
            _stableFaceFrames = 0;
            _previousFaceRect = null;
            await controller.startImageStream(_processCameraImage);
          }
        } catch (error) {
          debugPrint('Camera stream restart error: $error');
        }
      }

      if (mounted) {
        setState(() {
          _isCapturing = false;
        });
      }
    }
  }

  Future<void> _submitAttendance() async {
    if (_attendanceSubmissionStarted) return;
    _attendanceSubmissionStarted = true;

    var title = 'Attendance failed';
    var message = 'Attendance could not be recorded. Please try again.';
    var isSuccess = false;

    try {
      final locationAge = DateTime.now().difference(widget.locationCapturedAt);
      if (locationAge.isNegative || locationAge > const Duration(minutes: 2)) {
        throw const ApiException(
          'The location check expired before attendance was recorded. Please scan the office QR code again.',
          kind: ApiFailureKind.invalidResponse,
        );
      }

      final attendanceType = widget.attendanceType.toLowerCase().replaceAll(
        RegExp(r'[^a-z]'),
        '',
      );
      if (attendanceType != 'checkin' && attendanceType != 'checkout') {
        throw const ApiException(
          'The attendance type is invalid.',
          kind: ApiFailureKind.invalidResponse,
        );
      }

      final now = DateTime.now();
      String twoDigits(int value) => value.toString().padLeft(2, '0');
      final date =
          '${now.year.toString().padLeft(4, '0')}-${twoDigits(now.month)}-${twoDigits(now.day)}';
      final time =
          '${twoDigits(now.hour)}:${twoDigits(now.minute)}:${twoDigits(now.second)}';
      final prefix = attendanceType;
      final response = await _apiService.markAttendance(
        bearerToken: widget.authToken,
        payload: {
          'attendance_type': attendanceType,
          'branch_id': widget.branchId,
          '${prefix}_date': date,
          '${prefix}_time': time,
          '${prefix}_latitude': widget.currentLatitude.toStringAsFixed(6),
          '${prefix}_longitude': widget.currentLongitude.toStringAsFixed(6),
        },
      );

      isSuccess = true;
      title = 'Attendance marked';
      message = response['message']?.toString().trim().isNotEmpty == true
          ? response['message'].toString()
          : '${widget.attendanceType} marked successfully.';
    } on ApiException catch (error) {
      message = error.message;
    } catch (_) {
      message = 'Attendance could not be recorded. Please try again.';
    }

    if (!mounted) return;
    Navigator.of(context).pop(
      AttendanceSubmissionResult(
        isSuccess: isSuccess,
        title: title,
        message: message,
      ),
    );
  }

  /*
   * Is function ka maqsad attempt response parse karke screen state update karna hai.
   */
  bool _recordAttemptResponse(
    Map<String, dynamic> response,
    int attempt,
    int maxAttempts,
  ) {
    final rawResults = response['frame_results'];
    final attemptFrames = rawResults is List
        ? rawResults
              .whereType<Map>()
              .map((frame) {
                final normalized = Map<String, dynamic>.from(frame);
                normalized['frame'] = attempt;
                return FaceFrameResult.fromJson(normalized);
              })
              .toList(growable: false)
        : const <FaceFrameResult>[];
    final requiredFrames = response['required_successful_frames'] is num
        ? (response['required_successful_frames'] as num).toInt()
        : 1;
    final verified = isAttendanceVerified(
      backendVerified: response['verified'] == true,
      frames: attemptFrames,
      requiredSuccessfulFrames: requiredFrames,
    );

    final allFrames = [..._frameResults, ...attemptFrames];
    _frameResults = allFrames;

    var liveTotal = 0.0;
    var spoofTotal = 0.0;
    var probabilityCount = 0;
    final frameErrors = <String>[];
    for (final frame in allFrames) {
      if (frame.error?.isNotEmpty == true) {
        frameErrors.add('Attempt ${frame.frameNumber}: ${frame.error}');
      }
      if (frame.liveProbability != null && frame.spoofProbability != null) {
        liveTotal += frame.liveProbability!;
        spoofTotal += frame.spoofProbability!;
        probabilityCount++;
      }
    }

    if (probabilityCount > 0) {
      _liveProbability =
          '${(liveTotal / probabilityCount * 100).toStringAsFixed(1)}%';
      _spoofProbability =
          '${(spoofTotal / probabilityCount * 100).toStringAsFixed(1)}%';
    }

    if (mounted) {
      setState(() {
        _verificationComplete = verified;
        _boxColor = verified ? Colors.green : Colors.red;
        _statusMessage = verified
            ? 'Identity verified successfully'
            : attempt < maxAttempts
            ? 'Verification failed. Attempt ${attempt} of ${maxAttempts}; trying next image...'
            : 'Verification failed after ${maxAttempts} attempts.'
                  '${frameErrors.isNotEmpty ? ' ${frameErrors.take(2).join(' ')}' : ''}';
      });
    }

    return verified;
  }

  /*
   * Is function ka maqsad verification ke baad temporary image file delete karna hai.
   */
  Future<void> _deleteTemporaryImage(XFile image) async {
    try {
      final file = File(image.path);
      if (await file.exists()) await file.delete();
    } catch (error) {
      debugPrint('Temporary image cleanup error: $error');
    }
  }

  /*
   * Is function ka maqsad verification error ko user-friendly message mein badalna hai.
   */
  String _verificationErrorMessage(Object error) {
    if (error is ApiException) {
      switch (error.kind) {
        case ApiFailureKind.timeout:
          return 'Verification request timed out. Please retry.';
        case ApiFailureKind.connection:
          return 'Verification server is unavailable. Check your connection.';
        case ApiFailureKind.http:
          return 'Server error ${error.statusCode ?? ''}: ${error.message}';
        case ApiFailureKind.invalidResponse:
          return 'Verification server returned an invalid response.';
      }
    }
    final message = error.toString();
    final normalized = message.toLowerCase();

    if (normalized.contains('no face detected')) {
      return 'Backend could not detect a face in a captured image.';
    }
    if (normalized.contains('multiple faces')) {
      return 'Backend detected multiple faces. Keep only one face in view.';
    }
    if (normalized.contains('socketexception') ||
        normalized.contains('timed out') ||
        normalized.contains('failed host lookup')) {
      return 'Could not reach the verification server. Check network connection.';
    }
    if (normalized.contains('camera') || normalized.contains('capture')) {
      return 'Camera capture failed. Please keep the camera open and retry.';
    }
    if (normalized.contains('400') || normalized.contains('413')) {
      return 'Server rejected the captured images: $message';
    }
    if (normalized.contains('500') ||
        normalized.contains('502') ||
        normalized.contains('503')) {
      return 'Verification server error. Please try again shortly.';
    }
    return 'Verification failed. Please try again.';
  }

  @override
  /*
   * Is function ka maqsad camera aur image detector resources release karna hai.
   */
  void dispose() {
    _cameraController?.dispose();
    _faceDetector.close();
    _apiService.close();
    super.dispose();
  }

  @override
  /*
   * Is function ka maqsad camera verification interface render karna hai.
   */
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          _buildCameraPreview(),

          if (_isCameraInitialized && _faceRect != null && _imageSize != null)
            Positioned.fill(
              child: CustomPaint(
                painter: FaceBoxPainter(
                  faceRect: _faceRect!,
                  imageSize: _imageSize!,
                  boxColor: _boxColor,
                ),
              ),
            ),

          SafeArea(
            child: Column(
              children: [
                _buildTopBar(),
                const Spacer(),
                _buildVerificationInfo(),
              ],
            ),
          ),

          if (_errorMessage != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Camera Error: $_errorMessage',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                ),
              ),
            ),

          if (!_isCameraInitialized && _errorMessage == null)
            const Center(child: CircularProgressIndicator(color: Colors.white)),
        ],
      ),
    );
  }

  /*
   * Is function ka maqsad camera preview ya initialization status dikhana hai.
   */
  Widget _buildCameraPreview() {
    if (!_isCameraInitialized || _cameraController == null) {
      return const ColoredBox(color: Colors.black);
    }

    final controller = _cameraController!;
    return Positioned.fill(
      child: ClipRect(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isLandscape =
                MediaQuery.orientationOf(context) == Orientation.landscape;
            final previewAspectRatio = isLandscape
                ? controller.value.aspectRatio
                : 1 / controller.value.aspectRatio;
            final viewportAspectRatio =
                constraints.maxWidth / constraints.maxHeight;
            final previewWidth = previewAspectRatio > viewportAspectRatio
                ? constraints.maxHeight * previewAspectRatio
                : constraints.maxWidth;
            final previewHeight = previewAspectRatio > viewportAspectRatio
                ? constraints.maxHeight
                : constraints.maxWidth / previewAspectRatio;

            return Center(
              child: SizedBox(
                width: previewWidth,
                height: previewHeight,
                child: CameraPreview(controller),
              ),
            );
          },
        ),
      ),
    );
  }

  /*
   * Is function ka maqsad verification screen ka title aur close action dikhana hai.
   */
  Widget _buildTopBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      color: Colors.black.withValues(alpha: 0.45),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back, color: Colors.white),
          ),
          const SizedBox(width: 8),
          const Text(
            'Face Verification',
            style: TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          const Spacer(),
          Text(
            widget.attendanceType,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  /*
   * Is function ka maqsad verification status aur frame progress dikhana hai.
   */
  Widget _buildVerificationInfo() {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.58,
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.75),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Employee ID: ${widget.employeeId}',
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),

              const SizedBox(height: 12),

              Row(
                children: [
                  Icon(Icons.circle, color: _boxColor, size: 12),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _statusMessage,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              Row(
                children: [
                  Expanded(
                    child: _probabilityCard(
                      title: 'Live Probability',
                      value: _liveProbability,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _probabilityCard(
                      title: 'Spoof Probability',
                      value: _spoofProbability,
                    ),
                  ),
                ],
              ),

              if (_frameResults.isNotEmpty) ...[
                const SizedBox(height: 8),
                Theme(
                  data: Theme.of(
                    context,
                  ).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: EdgeInsets.zero,
                    iconColor: Colors.white70,
                    collapsedIconColor: Colors.white70,
                    title: Text(
                      'Individual frame results (${_frameResults.length})',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    children: _frameResults.map(_buildFrameResult).toList(),
                  ),
                ),
              ],

              const SizedBox(height: 16),

              const Text(
                'Keep your face clearly visible and look towards the camera.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /*
   * Is function ka maqsad ek frame ke liveness aur identity results dikhana hai.
   */
  Widget _buildFrameResult(FaceFrameResult frame) {
    /*
     * Is local helper ka maqsad probability ko percent text mein dikhana hai.
     */
    String percent(double? value) =>
        value == null ? '--' : '${(value * 100).toStringAsFixed(1)}%';

    /*
     * Is local helper ka maqsad face similarity ko readable number mein dikhana hai.
     */
    String similarity(double? value) =>
        value == null ? '--' : value.toStringAsFixed(3);

    final status = frame.frameVerified
        ? 'Verified'
        : frame.error?.isNotEmpty == true
        ? 'Frame error'
        : frame.isLive == false
        ? 'Liveness failed'
        : !frame.faceVerified
        ? 'Identity mismatch'
        : 'Failed';

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Frame ${frame.frameNumber}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                status,
                style: TextStyle(
                  color: frame.frameVerified
                      ? Colors.greenAccent
                      : Colors.redAccent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            'Live ${percent(frame.liveProbability)}  •  '
            'Spoof ${percent(frame.spoofProbability)}  •  '
            'Similarity ${similarity(frame.faceSimilarity)}',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          if (frame.error?.isNotEmpty == true)
            Text(
              frame.error!,
              style: const TextStyle(color: Colors.orangeAccent, fontSize: 12),
            ),
        ],
      ),
    );
  }

  /*
   * Is function ka maqsad probability value ko chhote info card mein dikhana hai.
   */
  Widget _probabilityCard({required String title, required String value}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

/*
 * Is painter ka maqsad camera preview par detected face ka box draw karna hai.
 */
class FaceBoxPainter extends CustomPainter {
  final Rect faceRect;
  final Size imageSize;
  final Color boxColor;

  FaceBoxPainter({
    required this.faceRect,
    required this.imageSize,
    required this.boxColor,
  });

  @override
  /*
   * Is function ka maqsad detected face ke gird visual box paint karna hai.
   */
  void paint(Canvas canvas, Size size) {
    if (imageSize.width <= 0 || imageSize.height <= 0) return;

    final scale = math.max(
      size.width / imageSize.width,
      size.height / imageSize.height,
    );

    final displayedWidth = imageSize.width * scale;
    final displayedHeight = imageSize.height * scale;

    final offsetX = (size.width - displayedWidth) / 2;
    final offsetY = (size.height - displayedHeight) / 2;

    final mirroredRect = Rect.fromLTRB(
      imageSize.width - faceRect.right,
      faceRect.top,
      imageSize.width - faceRect.left,
      faceRect.bottom,
    );

    final rect = Rect.fromLTRB(
      mirroredRect.left * scale + offsetX,
      mirroredRect.top * scale + offsetY,
      mirroredRect.right * scale + offsetX,
      mirroredRect.bottom * scale + offsetY,
    );

    final paint = Paint()
      ..color = boxColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(12)),
      paint,
    );
  }

  @override
  /*
   * Is function ka maqsad purane aur naye face box data compare karna hai.
   */
  bool shouldRepaint(covariant FaceBoxPainter oldDelegate) {
    return oldDelegate.faceRect != faceRect ||
        oldDelegate.imageSize != imageSize ||
        oldDelegate.boxColor != boxColor;
  }
}
