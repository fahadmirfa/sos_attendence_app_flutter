import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;

import 'api_config.dart';
import '../firebase_options.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

class NotificationService {
  NotificationService._();

  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'default_channel',
    'General Notifications',
    description: 'Attendance app updates',
    importance: Importance.max,
  );
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) return;
    await _initializeLocalNotifications();
    FirebaseMessaging.onMessage.listen(_showNotification);
    _initialized = true;
  }

  static Future<void> requestPermissionAndRegister(String authToken) async {
    if (authToken.trim().isEmpty) return;
    try {
      var settings = await _messaging.getNotificationSettings();
      if (settings.authorizationStatus == AuthorizationStatus.notDetermined) {
        settings = await _messaging.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
      }
      debugPrint(
        'NOTIFICATION_PERMISSION: ${settings.authorizationStatus.name}',
      );
      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
      final fcmToken = await _messaging.getToken();
      if (fcmToken != null && fcmToken.isNotEmpty) {
        debugPrint('FCM_TOKEN: $fcmToken');
        await _sendToken(authToken, fcmToken);
      }
      _messaging.onTokenRefresh.listen((token) {
        if (token.isNotEmpty) {
          debugPrint('FCM_TOKEN_REFRESHED: $token');
          _sendToken(authToken, token);
        }
      });
    } catch (error) {
      debugPrint('Notification registration failed: $error');
    }
  }

  static Future<void> _sendToken(String authToken, String fcmToken) async {
    try {
      final response = await http
          .post(
            Uri.parse(ApiConfig.updateFcmApiUrl),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${authToken.trim()}',
            },
            body: jsonEncode({'fcm_token': fcmToken}),
          )
          .timeout(const Duration(seconds: 15));
      final decoded = jsonDecode(response.body);
      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          decoded is! Map<String, dynamic> ||
          decoded['success'] != true) {
        debugPrint('FCM token update failed: ${response.body}');
      } else {
        debugPrint(
          'FCM token updated for ${decoded['data']?['erp_number'] ?? 'employee'}.',
        );
      }
    } catch (error) {
      debugPrint('FCM token update failed: $error');
    }
  }

  static Future<void> _initializeLocalNotifications() async {
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );
    await _localNotifications.initialize(settings: settings);
    final android = _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(_channel);
  }

  static Future<void> _showNotification(RemoteMessage message) async {
    debugPrint(
      'FCM_MESSAGE_RECEIVED: id=${message.messageId}, '
      'hasNotification=${message.notification != null}, data=${message.data}',
    );
    final title =
        message.notification?.title ?? message.data['title']?.toString();
    final body = message.notification?.body ?? message.data['body']?.toString();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'default_channel',
        'General Notifications',
        channelDescription: 'Attendance app updates',
        importance: Importance.max,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );
    await _localNotifications.show(
      id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title: title ?? 'Attendance notification',
      body: body ?? '',
      notificationDetails: details,
    );
  }
}
