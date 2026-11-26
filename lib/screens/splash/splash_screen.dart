import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
import '../auth/login_screen.dart';

/*
 * Is screen ka maqsad app ka welcome view dikhakar login kholna hai.
 */
class SplashScreen extends StatefulWidget {
  /*
   * Is constructor ka maqsad splash screen widget banana hai.
   */
  const SplashScreen({super.key});

  @override
  /*
   * Is function ka maqsad splash screen ka mutable state tayar karna hai.
   */
  State<SplashScreen> createState() => _SplashScreenState();
}

/*
 * Is state class ka maqsad splash timer aur screen lifecycle sambhalna hai.
 */
class _SplashScreenState extends State<SplashScreen> {
  @override
  /*
   * Is function ka maqsad splash shuru karke kuch dair baad login kholna hai.
   */
  void initState() {
    super.initState();

    Future.delayed(const Duration(seconds: 2), () {
      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    });
  }

  @override
  /*
   * Is function ka maqsad app launch ka splash UI render karna hai.
   */
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 100,
              width: 100,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(
                Icons.business_rounded,
                color: Colors.white,
                size: 55,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'EMPLOYEE ATTENDANCE',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
