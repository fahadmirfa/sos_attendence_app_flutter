import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/attendance_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';
import '../../utils/app_colors.dart';

/*
 * Attendance API se history load karta hai aur existing cards mein render karta hai.
 */
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<AttendanceModel> _attendanceList = const [];
  int _selectedDays = 7;
  String _sorting = 'asc';
  bool _isLoading = true;
  String? _errorMessage;
  int _requestGeneration = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_loadHistory());
    });
  }

  Future<void> _loadHistory() async {
    final requestGeneration = ++_requestGeneration;
    final authToken = context.read<AuthProvider>().authToken;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final apiService = ApiService(bearerToken: authToken);
    try {
      final records = await apiService.getAttendanceHistory(
        limit: _selectedDays,
        days: _selectedDays,
        sorting: _sorting,
        bearerToken: authToken,
      );
      if (!mounted || requestGeneration != _requestGeneration) return;
      setState(() {
        _attendanceList = records.map(AttendanceModel.fromJson).toList();
      });
    } on ApiException catch (error) {
      if (!mounted || requestGeneration != _requestGeneration) return;
      setState(() => _errorMessage = error.message);
    } catch (_) {
      if (!mounted || requestGeneration != _requestGeneration) return;
      setState(() => _errorMessage = 'Could not load attendance history.');
    } finally {
      apiService.close();
      if (mounted && requestGeneration == _requestGeneration) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _changeDays(int? days) {
    if (days == null || days == _selectedDays) return;
    setState(() => _selectedDays = days);
    unawaited(_loadHistory());
  }

  void _changeSorting(String? sorting) {
    if (sorting == null || sorting == _sorting) return;
    setState(() => _sorting = sorting);
    unawaited(_loadHistory());
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final filterWidth =
                  ((constraints.maxWidth - 10) / 2)
                      .clamp(125.0, 145.0)
                      .toDouble();
              return Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  SizedBox(
                    width: filterWidth,
                    child: _buildDropdown<int>(
                      value: _selectedDays,
                      items: const [
                        DropdownMenuItem(value: 7, child: Text('Last 7 days')),
                        DropdownMenuItem(value: 30, child: Text('Last 30 days')),
                      ],
                      onChanged: _changeDays,
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: filterWidth,
                    child: _buildDropdown<String>(
                      value: _sorting,
                      items: const [
                        DropdownMenuItem(
                          value: 'asc',
                          child: Text('Ascending'),
                        ),
                        DropdownMenuItem(
                          value: 'desc',
                          child: Text('Descending'),
                        ),
                      ],
                      onChanged: _changeSorting,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        Expanded(child: _buildContent()),
      ],
    );
  }

  Widget _buildDropdown<T>({
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 19),
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
          items: items,
          onChanged: _isLoading ? null : onChanged,
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded, color: AppColors.danger, size: 38),
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () => unawaited(_loadHistory()),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    if (_attendanceList.isEmpty) {
      return const Center(
        child: Text(
          'No attendance records found for this period.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _attendanceList.length,
      itemBuilder: (context, index) {
        final attendance = _attendanceList[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                attendance.date,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 18),
              _attendanceRow(
                icon: Icons.login_rounded,
                color: AppColors.success,
                title: 'Check In',
                time: attendance.checkInTime,
                building: attendance.checkInBuilding,
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Divider(color: AppColors.border),
              ),
              _attendanceRow(
                icon: Icons.logout_rounded,
                color: AppColors.danger,
                title: 'Check Out',
                time: attendance.checkOutTime,
                building: attendance.checkOutBuilding,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _attendanceRow({
    required IconData icon,
    required Color color,
    required String title,
    required String time,
    required String building,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 38,
          width: 38,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                time,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 15,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      building,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
