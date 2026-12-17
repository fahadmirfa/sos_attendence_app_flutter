import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'providers/auth_provider.dart';
import 'providers/navigation_provider.dart';

import 'screens/splash/splash_screen.dart';
import 'screens/auth/login_screen.dart';

import 'utils/app_colors.dart';
import 'services/api_service.dart';
import 'services/notification_service.dart';

/*
 * Is function ka maqsad Flutter setup ke baad attendance app start karna hai.
 */
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  await NotificationService.initialize();

  ApiService().testConnection();

  runApp(const AttendanceApp());
}

/*
 * Is class ka maqsad providers aur app ki root configuration tayar karna hai.
 */
class AttendanceApp extends StatelessWidget {
  /*
   * Is constructor ka maqsad root app widget banana hai.
   */
  const AttendanceApp({super.key});

  @override
  /*
   * Is function ka maqsad providers ke andar main Material app render karna hai.
   */
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => NavigationProvider()),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'SOS Attendence',

        theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: AppColors.background,
          colorScheme: ColorScheme.fromSeed(
            seedColor: AppColors.primary,
            primary: AppColors.primary,
          ),
          appBarTheme: const AppBarTheme(centerTitle: false),
        ),

        initialRoute: '/',
        routes: {
          '/': (context) => const SplashScreen(),
          '/login': (context) => const LoginScreen(),
        },
      ),
    );
  }
}
