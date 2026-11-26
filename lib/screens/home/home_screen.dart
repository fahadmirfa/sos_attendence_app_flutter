import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sos_attendence_app/screens/home/qr_scanner_screen.dart';

import '../../providers/auth_provider.dart';
import '../../providers/navigation_provider.dart';
import '../../utils/app_colors.dart';
import '../../widgets/attendance_card.dart';
import '../../widgets/custom_bottom_navigation.dart';
import '../history/history_screen.dart';
import '../profile/profile_screen.dart';
import 'official_visit_screen.dart';

/*
 * Is screen ka maqsad dashboard, history aur profile tabs ko ek jagah dikhana hai.
 */
class HomeScreen extends StatelessWidget {
  /*
   * Is constructor ka maqsad main home screen widget banana hai.
   */
  const HomeScreen({super.key});

  @override
  /*
   * Is function ka maqsad selected tab ke mutabiq home layout render karna hai.
   */
  Widget build(BuildContext context) {
    return Consumer<NavigationProvider>(
      builder: (context, navigation, child) {
        final titles = ['Dashboard', 'Attendance History', 'My Profile'];

        final pages = [
          const _DashboardContent(),
          const HistoryScreen(),
          const ProfileScreen(),
        ];

        return Scaffold(
          backgroundColor: AppColors.background,

          appBar: AppBar(
            backgroundColor: AppColors.background,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            titleSpacing: 20,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titles[navigation.selectedIndex],
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                  ),
                ),
                const Text(
                  'SOS Employee Attendance',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 18),
                child: Material(
                  color: Colors.white,
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: 'Notifications',
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('No new notifications.'),
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.notifications_none_rounded,
                      color: AppColors.primary,
                      size: 23,
                    ),
                  ),
                ),
              ),
            ],
          ),

          body: IndexedStack(index: navigation.selectedIndex, children: pages),

          bottomNavigationBar: const CustomBottomNavigation(),
        );
      },
    );
  }
}

/*
 * Is widget ka maqsad employee welcome aur attendance actions dikhana hai.
 */
class _DashboardContent extends StatelessWidget {
  /*
   * Is constructor ka maqsad dashboard content widget banana hai.
   */
  const _DashboardContent();

  /*
   * Is function ka maqsad user ko chhota status message dikhana hai.
   */
  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  /*
   * Is function ka maqsad employee name aur attendance actions render karna hai.
   */
  Widget build(BuildContext context) {
    final employeeName = context.select<AuthProvider, String>(
      (auth) =>
          auth.employeeName.isNotEmpty ? auth.employeeName : auth.employeeCode,
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFC62828), Color(0xFFE53935)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.20),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.waving_hand_rounded,
                            color: Color(0xFFFFD166),
                            size: 15,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'WELCOME BACK',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Icon(
                      Icons.calendar_month_rounded,
                      color: Colors.white.withValues(alpha: 0.8),
                      size: 21,
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  employeeName.isEmpty ? 'Employee' : employeeName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  'Your attendance, all in one place.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.82),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 22),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        color: Colors.white,
                        size: 16,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Account active',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 30),

          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Quick actions',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 5),
                    Text(
                      'Choose an attendance activity',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Icon(
                  Icons.grid_view_rounded,
                  size: 19,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),

          const SizedBox(height: 17),

          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            childAspectRatio: 1.04,
            children: [
              AttendanceCard(
                title: 'Check In',
                icon: Icons.login_rounded,
                color: AppColors.success,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          const QRScannerScreen(attendanceType: 'Check In'),
                    ),
                  );
                },
              ),

              AttendanceCard(
                title: 'Check Out',
                icon: Icons.logout_rounded,
                color: AppColors.danger,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          const QRScannerScreen(attendanceType: 'Check Out'),
                    ),
                  );
                },
              ),

              AttendanceCard(
                title: 'Official Visit Attendance',
                icon: Icons.business_center_outlined,
                color: AppColors.warning,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => OfficialVisitScreen()),
                  );
                },
              ),
              AttendanceCard(
                title: 'Visit Attendance History',
                icon: Icons.history_rounded,
                color: Colors.blue,
                onTap: () {
                  context.read<NavigationProvider>().changeIndex(1);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
