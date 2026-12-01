import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../../utils/app_colors.dart';
import 'package:file_picker/file_picker.dart';
import '../../providers/auth_provider.dart';
import '../../providers/official_visit_provider.dart';
import '../../services/api_service.dart';

/*
 * Is screen ka maqsad official visit attendance details enter karwana hai.
 */
class OfficialVisitScreen extends StatefulWidget {
  /*
   * Is constructor ka maqsad official visit form screen banana hai.
   */
  const OfficialVisitScreen({super.key});

  @override
  /*
   * Is function ka maqsad official visit form ka state object banana hai.
   */
  State<OfficialVisitScreen> createState() => _OfficialVisitScreenState();
}

/*
 * Is state class ka maqsad visit form fields aur submission state manage karna hai.
 */
class _OfficialVisitScreenState extends State<OfficialVisitScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _otherReasonController = TextEditingController();

  final TextEditingController _detailController = TextEditingController();

  String? _selectedReason;

  TimeOfDay? _checkInTime;
  TimeOfDay? _checkOutTime;

  PlatformFile? _selectedFile;

  bool _isSubmitting = false;

  final List<String> _reasons = [
    'Outstation Visit',
    'Official Meeting',
    'Official Emergency',
    'Domestic Shipment',
    'Other',
  ];

  /*
   * Is function ka maqsad check-in ya check-out ka waqt select karna hai.
   */
  Future<void> _selectTime(bool isCheckIn) async {
    final TimeOfDay? pickedTime = await showTimePicker(
      context: context,
      initialTime: isCheckIn
          ? (_checkInTime ?? TimeOfDay.now())
          : (_checkOutTime ?? TimeOfDay.now()),
    );

    if (pickedTime != null) {
      setState(() {
        if (isCheckIn) {
          _checkInTime = pickedTime;
        } else {
          _checkOutTime = pickedTime;
        }
      });
    }
  }

  /*
   * Is function ka maqsad form ke liye supporting file select karna hai.
   */
  Future<void> _pickAttachment() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        allowMultiple: false,
        withData: false,
      );

      if (result != null && result.files.isNotEmpty) {
        setState(() {
          _selectedFile = result.files.first;
        });
      }
    } catch (e) {
      _showMessage('Unable to select attachment: $e');
    }
  }

  /*
   * Is function ka maqsad selected supporting file ko form se hatana hai.
   */
  void _removeAttachment() {
    setState(() {
      _selectedFile = null;
    });
  }

  /*
   * Is function ka maqsad selected time ko readable text mein dikhana hai.
   */
  String _formatTime(TimeOfDay? time) {
    if (time == null) return 'Select Time';

    return time.format(context);
  }

  /*
   * Is function ka maqsad form ka status message user ko dikhana hai.
   */
  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _showSubmitResult({required bool isSuccess, required String message}) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          elevation: 0,
          duration: const Duration(seconds: 3),
          content: Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
            decoration: BoxDecoration(
              color: isSuccess ? const Color(0xFF236B4D) : const Color(0xFF9E3030),
              borderRadius: BorderRadius.circular(15),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .14),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: [
                Icon(
                  isSuccess ? Icons.check_circle_rounded : Icons.error_rounded,
                  color: Colors.white,
                  size: 21,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    message,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
  }

  void _showSubmitResultOnPreviousScreen(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    Navigator.pop(context, true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      messenger.showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF236B4D),
          content: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(child: Text(message)),
            ],
          ),
        ),
      );
    });
  }

  /*
   * Is function ka maqsad visit form validate karke submission complete karna hai.
   */
  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_checkInTime == null || _checkOutTime == null) {
      _showMessage('Please select both Check In and Check Out times.');
      return;
    }

    if (_checkOutTime!.hour * 60 + _checkOutTime!.minute <
        _checkInTime!.hour * 60 + _checkInTime!.minute) {
      _showMessage('Check Out time cannot be earlier than Check In time.');
      return;
    }

    setState(() {
      _isSubmitting = true;
    });
    final authToken = context.read<AuthProvider>().authToken;
    final provider = OfficialVisitProvider(authToken: authToken);
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw const ApiException(
          'Location permission is required to submit an official visit.',
          kind: ApiFailureKind.invalidResponse,
        );
      }
      final position = await Geolocator.getCurrentPosition();
      final address = await _resolveAddress(position.latitude, position.longitude);
      final selectedReason = _selectedReason == 'Other'
          ? _otherReasonController.text.trim()
          : _selectedReason!;
      final response = await provider.submit(
        reason: selectedReason,
        visitDetail: _detailController.text.trim(),
        checkInTime: _apiTime(_checkInTime!),
        checkOutTime: _apiTime(_checkOutTime!),
        latitude: position.latitude.toStringAsFixed(6),
        longitude: position.longitude.toStringAsFixed(6),
        address: address,
        filePath: _selectedFile?.path ?? '',
      );
      if (!mounted) return;
      final apiMessage = response['message']?.toString().trim();
      _showSubmitResultOnPreviousScreen(
        apiMessage?.isNotEmpty == true
            ? apiMessage!
            : 'Your official visit application was submitted successfully.',
      );
    } on ApiException catch (error) {
      if (mounted) {
        _showSubmitResult(isSuccess: false, message: error.message);
      }
    } catch (error) {
      if (mounted) {
        final details = error.toString();
        final message = details.contains('CERTIFICATE_VERIFY_FAILED') ||
                details.contains('HandshakeException')
            ? 'Secure connection to the attendance server failed. The server SSL certificate chain must be fixed.'
            : 'Could not submit official visit: $error';
        _showSubmitResult(isSuccess: false, message: message);
      }
    } finally {
      provider.dispose();
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  String _apiTime(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}:00';

  Future<String> _resolveAddress(double latitude, double longitude) async {
    try {
      final placemarks = await placemarkFromCoordinates(latitude, longitude);
      if (placemarks.isEmpty) return _coordinateAddress(latitude, longitude);
      final place = placemarks.first;
      final parts = <String?>[
        place.name,
        place.street,
        place.subLocality,
        place.locality,
        place.subAdministrativeArea,
        place.administrativeArea,
        place.postalCode,
        place.country,
      ]
          .map((part) => part?.trim())
          .whereType<String>()
          .where((part) => part.isNotEmpty)
          .toSet()
          .toList();
      return parts.isEmpty ? _coordinateAddress(latitude, longitude) : parts.join(', ');
    } catch (_) {
      return _coordinateAddress(latitude, longitude);
    }
  }

  String _coordinateAddress(double latitude, double longitude) =>
      '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}';

  @override
  /*
   * Is function ka maqsad form ke controllers ko release karna hai.
   */
  void dispose() {
    _otherReasonController.dispose();
    _detailController.dispose();
    super.dispose();
  }

  @override
  /*
   * Is function ka maqsad official visit attendance form render karna hai.
   */
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,

      appBar: AppBar(
        title: const Text(
          'Official Visit Attendance',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: AppColors.textPrimary,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
      ),

      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Select Reason
                _buildLabel('Select Reason'),

                const SizedBox(height: 9),

                DropdownButtonFormField<String>(
                  value: _selectedReason,
                  isExpanded: true,
                  decoration: _inputDecoration(
                    hint: 'Select visit reason',
                    icon: Icons.category_outlined,
                  ),
                  items: _reasons.map((reason) {
                    return DropdownMenuItem(value: reason, child: Text(reason));
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedReason = value;
                      _otherReasonController.clear();
                    });
                  },
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please select a reason';
                    }
                    return null;
                  },
                ),

                // Other Reason
                if (_selectedReason == 'Other') ...[
                  const SizedBox(height: 20),

                  _buildLabel('Enter Other Reason *'),

                  const SizedBox(height: 9),

                  TextFormField(
                    controller: _otherReasonController,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: _inputDecoration(
                      hint: 'Enter your reason',
                      icon: Icons.edit_note_rounded,
                    ),
                    validator: (value) {
                      if (_selectedReason == 'Other' &&
                          (value == null || value.trim().isEmpty)) {
                        return 'Other reason is required';
                      }
                      return null;
                    },
                  ),
                ],

                const SizedBox(height: 24),

                // Check In Time
                _buildLabel('Check In Time'),

                const SizedBox(height: 9),

                _buildTimePicker(
                  title: 'Check In',
                  time: _checkInTime,
                  icon: Icons.login_rounded,
                  color: AppColors.success,
                  onTap: () => _selectTime(true),
                ),

                const SizedBox(height: 20),

                // Check Out Time
                _buildLabel('Check Out Time'),

                const SizedBox(height: 9),

                _buildTimePicker(
                  title: 'Check Out',
                  time: _checkOutTime,
                  icon: Icons.logout_rounded,
                  color: AppColors.danger,
                  onTap: () => _selectTime(false),
                ),

                const SizedBox(height: 24),

                // Attachment
                _buildLabel('Attachment'),

                const SizedBox(height: 9),

                InkWell(
                  onTap: _pickAttachment,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.cloud_upload_outlined,
                          size: 40,
                          color: AppColors.primary,
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Select Attachment',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                        const Text(
                          'Browse files from your device',
                          style: TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_selectedFile != null) ...[
                  const SizedBox(height: 12),
                  ListTile(
                    leading: const Icon(
                      Icons.insert_drive_file,
                      color: AppColors.primary,
                    ),
                    title: Text(_selectedFile!.name),
                    subtitle: Text(
                      '${(_selectedFile!.size / 1024).toStringAsFixed(1)} KB',
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.close, color: Colors.red),
                      onPressed: _removeAttachment,
                    ),
                  ),
                ],

                const SizedBox(height: 24),

                // Visit Details
                _buildLabel('Enter Visit Detail'),

                const SizedBox(height: 9),

                TextFormField(
                  controller: _detailController,
                  maxLines: 5,
                  minLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: _inputDecoration(
                    hint: 'Enter your official visit details...',
                    icon: Icons.description_outlined,
                  ),
                ),

                const SizedBox(height: 30),

                // Submit Button
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _submitForm,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    child: _isSubmitting
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text(
                            'SUBMIT VISIT',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                  ),
                ),

                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /*
   * Is function ka maqsad form field ka consistent label banana hai.
   */
  Widget _buildLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, color: AppColors.textSecondary, size: 21),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    );
  }

  /*
   * Is function ka maqsad selected time ko pick karne wala field dikhana hai.
   */
  Widget _buildTimePicker({
    required String title,
    required TimeOfDay? time,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              height: 42,
              width: 42,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _formatTime(time),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),

            const Icon(Icons.access_time_rounded, color: AppColors.primary),
          ],
        ),
      ),
    );
  }
}
