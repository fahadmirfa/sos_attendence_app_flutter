import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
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
  final MobileScannerController _controller = MobileScannerController();

  bool _isScanned = false;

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

    setState(() {
      _isScanned = true;
    });

    await _controller.stop();

    if (!mounted) return;

    final employeeId = context.read<AuthProvider>().employeeCode.trim();
    if (employeeId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please log in before checking attendance.'),
        ),
      );
      Navigator.pop(context);
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FaceVerificationScreen(
          employeeId: employeeId,
          attendanceType: widget.attendanceType,
          qrValue: qrValue,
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
      body: Column(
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
    );
  }
}
