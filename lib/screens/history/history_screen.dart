import 'package:flutter/material.dart';

import '../../models/attendance_model.dart';
import '../../utils/app_colors.dart';

/*
 * Is screen ka maqsad employee ke attendance records ki list dikhana hai.
 */
class HistoryScreen extends StatelessWidget {
  /*
   * Is constructor ka maqsad history screen widget banana hai.
   */
  const HistoryScreen({super.key});

  static final List<AttendanceModel> attendanceList = [
    AttendanceModel(
      date: '2026-11-17',
      checkInTime: '09:00 AM',
      checkInBuilding: 'SOS Pakistan, Multan',
      checkOutTime: '05:15 PM',
      checkOutBuilding: 'SOS Pakistan, Multan',
    ),
    AttendanceModel(
      date: '2026-11-16',
      checkInTime: '08:45 AM',
      checkInBuilding: 'SOS Pakistan, Multan',
      checkOutTime: '05:00 PM',
      checkOutBuilding: 'SOS Pakistan, Multan',
    ),
    AttendanceModel(
      date: '2026-11-15',
      checkInTime: '09:10 AM',
      checkInBuilding: 'SOS Pakistan, Multan',
      checkOutTime: '04:50 PM',
      checkOutBuilding: 'SOS Pakistan, Multan',
    ),
    AttendanceModel(
      date: '2026-11-14',
      checkInTime: '08:55 AM',
      checkInBuilding: 'SOS Pakistan, Multan',
      checkOutTime: '05:10 PM',
      checkOutBuilding: 'SOS Pakistan, Multan',
    ),
  ];

  @override
  /*
   * Is function ka maqsad tamam attendance records ko list mein render karna hai.
   */
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Attendance Records',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 15),

        ...attendanceList.map((attendance) {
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
        }),
      ],
    );
  }

  /*
   * Is function ka maqsad check-in ya check-out ki detail wali row banana hai.
   */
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
