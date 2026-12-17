import 'package:geolocator/geolocator.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/navigation_provider.dart';
import '../../services/notification_service.dart';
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
  String? _locationBlockMessage;
  bool _checkingLocation = true;
  bool _locationPermissionPermanentlyDenied = false;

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

    final locationMessage = await _checkLocationForMocking();
    if (!mounted) return;
    if (locationMessage != null) {
      setState(() {
        _locationBlockMessage = locationMessage;
        _checkingLocation = false;
      });
      return;
    }

    final Widget nextScreen;
    if (auth.isAuthenticated) {
      NotificationService.requestPermissionAndRegister(auth.authToken);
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

  Future<String?> _checkLocationForMocking() async {
    _locationPermissionPermanentlyDenied = false;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return 'Turn on Location Services to continue.';
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        _locationPermissionPermanentlyDenied = true;
        return 'Allow location access in Settings to continue.';
      }
      if (permission == LocationPermission.denied) {
        return 'Location permission is required to verify this device.';
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: Duration(seconds: 25),
        ),
      );
      debugPrint('SPLASH_LOCATION_IS_MOCKED: ${position.isMocked}');
      if (position.isMocked) {
        return 'Mock location detected. Turn off the fake location app and try again.';
      }
      return null;
    } catch (error) {
      return 'Could not verify your location. Check Location Services and try again.';
    }
  }

  Future<void> _retryLocationCheck() async {
    setState(() {
      _checkingLocation = true;
      _locationBlockMessage = null;
    });
    await _restoreSessionAndContinue();
  }

  Future<void> _openLocationSettings() async {
    if (_locationPermissionPermanentlyDenied) {
      await Geolocator.openAppSettings();
    } else {
      await Geolocator.openLocationSettings();
    }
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
                    if (_checkingLocation)
                      SizedBox(
                        width: 34,
                        height: 34,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      )
                    else ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Text(
                          _locationBlockMessage ?? 'Location check required.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            height: 1.45,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        onPressed: _openLocationSettings,
                        icon: const Icon(Icons.settings_rounded),
                        label: const Text('Open Settings'),
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF9F171D),
                        ),
                      ),
                      TextButton(
                        onPressed: _retryLocationCheck,
                        child: const Text(
                          'Try again',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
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
