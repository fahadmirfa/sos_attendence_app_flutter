import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/navigation_provider.dart';
import '../utils/app_colors.dart';

/*
 * Is widget ka maqsad app ke tamam main tabs ke liye alag bottom bar dena hai.
 */
class CustomBottomNavigation extends StatelessWidget {
  /*
   * Is constructor ka maqsad reusable bottom bar widget banana hai.
   */
  const CustomBottomNavigation({super.key});

  @override
  /*
   * Is function ka maqsad selected tab ke sath bottom bar dikhana hai.
   */
  Widget build(BuildContext context) {
    return Consumer<NavigationProvider>(
      builder: (context, navigation, child) {
        return BottomNavigationBar(
          currentIndex: navigation.selectedIndex,
          onTap: navigation.changeIndex,
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.white,
          selectedItemColor: AppColors.primary,
          unselectedItemColor: AppColors.textSecondary,
          selectedFontSize: 12,
          unselectedFontSize: 12,
          elevation: 8,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.history_rounded),
              label: 'History',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person_outline_rounded),
              activeIcon: Icon(Icons.person_rounded),
              label: 'Profile',
            ),
          ],
        );
      },
    );
  }
}
