import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';

class CaptureProfileImageScreen extends StatefulWidget {
  const CaptureProfileImageScreen({super.key});

  @override
  State<CaptureProfileImageScreen> createState() =>
      _CaptureProfileImageScreenState();
}

class _CaptureProfileImageScreenState extends State<CaptureProfileImageScreen> {
  CameraController? _controller;
  List<CameraDescription> _cameras = const [];
  int _cameraIndex = 0;
  bool _isInitializing = true;
  bool _isCapturing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_initializeCamera());
  }

  Future<void> _initializeCamera({int? preferredIndex}) async {
    if (mounted) {
      setState(() {
        _isInitializing = true;
        _error = null;
      });
    }
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw CameraException('NoCamera', 'No camera found.');
      }
      _cameras = cameras;

      final frontIndex = cameras.indexWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
      );
      _cameraIndex = preferredIndex ?? (frontIndex >= 0 ? frontIndex : 0);
      final controller = CameraController(
        cameras[_cameraIndex],
        ResolutionPreset.high,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      final previous = _controller;
      _controller = controller;
      await previous?.dispose();
    } catch (error) {
      _error = error is CameraException
          ? error.description ?? 'Camera could not be opened.'
          : 'Camera could not be opened. Check camera permission and try again.';
    } finally {
      if (mounted) setState(() => _isInitializing = false);
    }
  }

  Future<void> _switchCamera() async {
    if (_isInitializing || _isCapturing || _cameras.length < 2) return;
    final nextIndex = (_cameraIndex + 1) % _cameras.length;
    final previous = _controller;
    _controller = null;
    await previous?.dispose();
    await _initializeCamera(preferredIndex: nextIndex);
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized || _isCapturing) {
      return;
    }
    setState(() => _isCapturing = true);
    try {
      final photo = await controller.takePicture();
      if (mounted) Navigator.of(context).pop(photo.path);
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Photo could not be captured. Please try again.';
          _isCapturing = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Take profile photo'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Switch camera',
            onPressed: _isInitializing || _cameras.length < 2
                ? null
                : _switchCamera,
            icon: const Icon(Icons.flip_camera_android_rounded),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (controller != null && controller.value.isInitialized)
            Center(child: CameraPreview(controller))
          else if (_isInitializing)
            const Center(child: CircularProgressIndicator(color: Colors.white))
          else
            Center(
              child: Padding(
                padding: const EdgeInsets.all(26),
                child: Text(
                  _error ?? 'Camera is unavailable.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
          if (_error != null && controller != null)
            Positioned(
              left: 20,
              right: 20,
              bottom: 112,
              child: Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 28,
            child: Center(
              child: GestureDetector(
                onTap: _isInitializing || _isCapturing || controller == null
                    ? null
                    : _capture,
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _isInitializing || controller == null
                        ? Colors.white38
                        : Colors.white,
                    border: Border.all(color: AppColors.primary, width: 5),
                  ),
                  child: _isCapturing
                      ? const Padding(
                          padding: EdgeInsets.all(20),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.primary,
                          ),
                        )
                      : const Icon(
                          Icons.camera_alt_rounded,
                          color: AppColors.primary,
                          size: 30,
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
