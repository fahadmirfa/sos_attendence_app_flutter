import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/navigation_provider.dart';
import '../auth/login_screen.dart';
import '../home/home_screen.dart';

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
    _restoreSessionAndContinue();
  }

  Future<void> _restoreSessionAndContinue() async {
    final auth = context.read<AuthProvider>();
    await Future.wait<void>([
      Future<void>.delayed(const Duration(seconds: 2)),
      auth.restoreSession(),
    ]);
    if (!mounted) return;

    final Widget nextScreen;
    if (auth.isAuthenticated) {
      context.read<NavigationProvider>().showHome();
      nextScreen = const HomeScreen();
    } else {
      nextScreen = const LoginScreen();
    }

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => nextScreen),
    );
  }

  @override
  /*
   * Is function ka maqsad app launch ka splash UI render karna hai.
   */
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF8E171B), Color(0xFFC62828), Color(0xFF651014)],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -100,
              right: -85,
              child: _GlowOrb(size: 290, opacity: 0.10),
            ),
            Positioned(
              bottom: -115,
              left: -110,
              child: _GlowOrb(size: 320, opacity: 0.08),
            ),
            SafeArea(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(34),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.28),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.18),
                            blurRadius: 40,
                            offset: const Offset(0, 18),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(26),
                        child: Image.asset(
                          'assets/logo.png',
                          height: 116,
                          width: 116,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                    const Text(
                      'SOS ATTENDENCE',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 9),
                    Text(
                      'A smarter way to stay on track',
                      style: TextStyle(
                        fontSize: 13,
                        letterSpacing: 0.3,
                        color: Colors.white.withValues(alpha: 0.78),
                      ),
                    ),
                    const SizedBox(height: 42),
                    SizedBox(
                      width: 34,
                      height: 34,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.size, required this.opacity});

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white.withValues(alpha: opacity),
    ),
  );
}
