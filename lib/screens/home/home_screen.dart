import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sos_attendence_app/screens/home/qr_scanner_screen.dart';

import '../../providers/navigation_provider.dart';
import '../../utils/app_colors.dart';
import '../../widgets/attendance_card.dart';
import '../../widgets/custom_bottom_navigation.dart';
import '../history/history_screen.dart';
import '../profile/profile_screen.dart';
import 'official_visit_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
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
            backgroundColor: Colors.white,
            elevation: 0,
            title: Text(
              titles[navigation.selectedIndex],
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 19,
              ),
            ),
            actions: [
              IconButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('No new notifications.')),
                  );
                },
                icon: const Icon(
                  Icons.notifications_none_rounded,
                  color: AppColors.primary,
                  size: 27,
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),

          body: IndexedStack(index: navigation.selectedIndex, children: pages),

          bottomNavigationBar: const CustomBottomNavigation(),
        );
      },
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent();

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome Back!',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
                SizedBox(height: 8),
                Text(
                  'Employee',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Manage your daily attendance here.',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          ),

          const SizedBox(height: 25),

          const Text(
            'Attendance Management',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),

          const SizedBox(height: 15),

          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            childAspectRatio: 1.15,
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
