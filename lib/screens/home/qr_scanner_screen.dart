import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../models/attendance_submission_result.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';
import '../../utils/app_colors.dart';
import 'face_verification_screen.dart';

/*
 * Is screen ka maqsad attendance ke liye location QR code scan karna hai.
 */
class QRScannerScreen extends StatefulWidget {
  final String attendanceType;

  /*
   * Is constructor ka maqsad scan honay wali attendance type set karna hai.
   */
  const QRScannerScreen({super.key, required this.attendanceType});

  @override
  /*
   * Is function ka maqsad scanner screen ka state object banana hai.
   */
  State<QRScannerScreen> createState() => _QRScannerScreenState();
}

/*
 * Is state class ka maqsad scanner controller aur QR scan lifecycle manage karna hai.
 */
class _QRScannerScreenState extends State<QRScannerScreen> {
  final MobileScannerController _controller = MobileScannerController(
    initialZoom: 0.25,
  );

  bool _isScanned = false;
  bool _isCheckingOffice = false;
  bool _returningAttendanceResult = false;

  @override
  /*
   * Is function ka maqsad scanner controller release karke resources saaf karna hai.
   */
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /*
   * Is function ka maqsad QR result check karke face verification kholna hai.
   */
  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_isScanned) return;

    if (capture.barcodes.isEmpty) return;

    final barcode = capture.barcodes.first;
    final qrValue = barcode.rawValue;

    if (qrValue == null || qrValue.trim().isEmpty) return;
    debugPrint('[Office Check] QR scan successful: ${qrValue.trim()}');

    setState(() {
      _isScanned = true;
    });

    await _controller.stop();

    if (!mounted) return;

    final auth = context.read<AuthProvider>();
    final employeeId = auth.employeeCode.trim();
    if (employeeId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please log in before checking attendance.'),
        ),
      );
      Navigator.pop(context);
      return;
    }

    await _checkOfficeAndContinue(
      qrId: qrValue.trim(),
      employeeId: employeeId,
      authToken: auth.authToken,
    );
  }

  Future<void> _checkOfficeAndContinue({
    required String qrId,
    required String employeeId,
    required String authToken,
  }) async {
    setState(() => _isCheckingOffice = true);
    final apiService = ApiService(bearerToken: authToken);

    try {
      final officeResponse = await apiService.getCompanyOffice(
        qrId: qrId,
        bearerToken: authToken,
      );
      debugPrint('[Office Check] Office API response: $officeResponse');
      final office = officeResponse['data'];
      final radiusRecord = officeResponse['radius'];
      if (office is! Map<String, dynamic> ||
          radiusRecord is! Map<String, dynamic>) {
        throw const ApiException(
          'The office server response is missing office or radius details.',
          kind: ApiFailureKind.invalidResponse,
        );
      }

      final branchId = office['id']?.toString().trim() ?? '';
      final radiusMeters = double.tryParse(
        radiusRecord['radius']?.toString() ?? '',
      );
      final officeId = office['id']?.toString().trim();
      final radiusOfficeId = radiusRecord['office_id']?.toString().trim();
      if (branchId.isEmpty ||
          radiusMeters == null ||
          !radiusMeters.isFinite ||
          radiusMeters <= 0 ||
          (officeId?.isNotEmpty == true &&
              radiusOfficeId?.isNotEmpty == true &&
              officeId != radiusOfficeId)) {
        throw const ApiException(
          'The office server returned an invalid radius.',
          kind: ApiFailureKind.invalidResponse,
        );
      }

      final officeName = office['name']?.toString().trim();
      final officeLatitude = double.tryParse(
        office['latitude']?.toString() ?? '',
      );
      final officeLongitude = double.tryParse(
        office['longitude']?.toString() ?? '',
      );
      debugPrint(
        '[Office Check] API office coordinates: '
        'latitude=${office['latitude']}, longitude=${office['longitude']}',
      );
      if (officeLatitude == null ||
          officeLongitude == null ||
          officeLatitude < -90 ||
          officeLatitude > 90 ||
          officeLongitude < -180 ||
          officeLongitude > 180) {
        throw const ApiException(
          'The office server returned invalid location coordinates.',
          kind: ApiFailureKind.invalidResponse,
        );
      }

      final position = await _getCurrentPosition();
      final locationCapturedAt = DateTime.now();
      debugPrint(
        '[Office Check] Current device coordinates: '
        'latitude=${position.latitude}, longitude=${position.longitude}',
      );
      if (position.accuracy > radiusMeters) {
        throw ApiException(
          'GPS accuracy is currently ${position.accuracy.toStringAsFixed(0)} m. '
          'Please enable precise location and try again.',
          kind: ApiFailureKind.invalidResponse,
        );
      }

      final distanceMeters = Geolocator.distanceBetween(
        position.latitude,
        position.longitude,
        officeLatitude,
        officeLongitude,
      );
      if (distanceMeters > radiusMeters) {
        await _showOfficeNotice(
          title: 'You are not in office',
          message:
              '${officeName?.isNotEmpty == true ? officeName : 'This office'} '
              'is ${distanceMeters.toStringAsFixed(0)} m away. '
              'Attendance is allowed within '
              '${radiusMeters.toStringAsFixed(radiusMeters == radiusMeters.roundToDouble() ? 0 : 1)} '
              'm of the office.',
        );
        return;
      }

      if (!mounted) return;
      final attendanceResult = await Navigator.push<AttendanceSubmissionResult>(
        context,
        MaterialPageRoute(
          builder: (_) => FaceVerificationScreen(
            employeeId: employeeId,
            attendanceType: widget.attendanceType,
            qrValue: qrId,
            branchId: branchId,
            authToken: authToken,
            currentLatitude: position.latitude,
            currentLongitude: position.longitude,
            locationCapturedAt: locationCapturedAt,
          ),
        ),
      );
      if (attendanceResult != null && mounted) {
        _returningAttendanceResult = true;
        Navigator.pop(context, attendanceResult);
      }
    } on ApiException catch (error) {
      if (mounted && !_returningAttendanceResult) {
        await _showOfficeNotice(
          title: 'Office check failed',
          message: error.message,
        );
      }
    } catch (error) {
      if (mounted && !_returningAttendanceResult) {
        await _showOfficeNotice(
          title: 'Location check failed',
          message: error is LocationServiceDisabledException
              ? 'Turn on your device location and try again.'
              : 'Could not verify your location. Check location permission and try again.',
        );
      }
    } finally {
      apiService.close();
      if (mounted && !_returningAttendanceResult) {
        setState(() {
          _isCheckingOffice = false;
          _isScanned = false;
        });
        try {
          await _controller.start();
        } catch (_) {
          // The scanner may have been disposed while another route was open.
        }
      }
    }
  }

  Future<Position> _getCurrentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationServiceDisabledException();
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw const PermissionDeniedException('Location permission was denied.');
    }

    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.best,
        timeLimit: Duration(seconds: 25),
      ),
    );
  }

  Future<void> _showOfficeNotice({
    required String title,
    required String message,
  }) async {
    final isOutsideOffice = title.toLowerCase() == 'you are not in office';
    final accent = isOutsideOffice ? AppColors.warning : AppColors.danger;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(26, 28, 26, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent.withValues(alpha: 0.11),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.13),
                      blurRadius: 22,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Icon(
                  isOutsideOffice
                      ? Icons.location_off_rounded
                      : Icons.location_searching_rounded,
                  color: accent,
                  size: 40,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                  child: const Text(
                    'OK',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  /*
   * Is function ka maqsad camera preview aur scanning instructions dikhana hai.
   */
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(
          '${widget.attendanceType} Scanner',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          Column(
            children: [
              const SizedBox(height: 35),

              const Text(
                'Scan QR Code',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 10),

              const Text(
                'Place the QR code inside the scanning frame',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),

              const SizedBox(height: 40),

              Expanded(
                child: Center(
                  child: Container(
                    width: 290,
                    height: 290,
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.secondary, width: 4),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    clipBehavior: Clip.hardEdge,
                    child: MobileScanner(
                      controller: _controller,
                      onDetect: _onDetect,
                    ),
                  ),
                ),
              ),

              if (_isScanned)
                const Padding(
                  padding: EdgeInsets.all(15),
                  child: Text(
                    'QR Code detected. Opening face verification...',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white),
                  ),
                ),

              const SizedBox(height: 20),

              IconButton(
                onPressed: () => _controller.toggleTorch(),
                icon: const Icon(
                  Icons.flashlight_on_rounded,
                  color: Colors.white,
                  size: 30,
                ),
              ),

              const Text('Flashlight', style: TextStyle(color: Colors.white70)),

              const SizedBox(height: 35),
            ],
          ),
          if (_isCheckingOffice)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black54,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: AppColors.primary),
                        SizedBox(height: 16),
                        Text('Checking office location...'),
                      ],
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
