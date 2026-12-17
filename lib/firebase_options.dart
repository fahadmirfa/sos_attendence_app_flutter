import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError('Firebase options are not configured for web.');
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'Firebase options are not configured for this platform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDkCGd-0-aJAb3naYDB9Y_urD3lmYPyQ_k',
    appId: '1:193851968080:android:fc368a7202cb099dc35f55',
    messagingSenderId: '193851968080',
    projectId: 'sos-attendance',
    storageBucket: 'sos-attendance.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyD3wCnMX7nE6PprlreqBoHkA2z7ie01SZ8',
    appId: '1:193851968080:ios:8d650b11b1b3edd8c35f55',
    messagingSenderId: '193851968080',
    projectId: 'sos-attendance',
    storageBucket: 'sos-attendance.firebasestorage.app',
    iosBundleId: 'com.sosattendencepakistan.sosAttendenceApp',
  );
}
