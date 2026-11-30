import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart';
import 'api_client.dart';
import '../config/app_config.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint("Handling a background message: ${message.messageId}");
}

class NotificationService {
  final ApiClient _apiClient;
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  NotificationService(this._apiClient);

  Future<void> init() async {
    // Request permission (especially for iOS)
    NotificationSettings settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    debugPrint(
      'Notification Permission status: ${settings.authorizationStatus}',
    );

    // Register background handler
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    // Initialize local notifications so we can show banners when app is foregrounded
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings();
    const InitializationSettings initializationSettings =
        InitializationSettings(
          android: initializationSettingsAndroid,
          iOS: initializationSettingsIOS,
        );

    await _localNotifications.initialize(settings: initializationSettings);

    // Listen for messages while app is in foreground
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      debugPrint('Foreground message received: ${message.messageId}');

      if (message.notification != null) {
        _showLocalNotification(message);
      }
    });

    // Listen for when the user taps on a notification from the background
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      debugPrint(
        'Notification tapped! Opened from background: ${message.data}',
      );
      // TODO: Handle routing to specific screens based on message.data['type']
    });

    // Auto-subscribe to platform-specific update topics
    _subscribeToPlatformUpdateTopic();
  }

  Future<void> _subscribeToPlatformUpdateTopic() async {
    try {
      final String name = defaultTargetPlatform == TargetPlatform.android
          ? 'android_app_update'
          : 'ios_app_update';
      final String topic = AppConfig.topic(name);

      debugPrint('Subscribing to app update topic: $topic');
      await _messaging.subscribeToTopic(topic);
      // A staging build installed over the store app (same app id) keeps
      // its subscriptions: drop the other environments' topics.
      for (final env in ['prod', 'staging', 'dev']) {
        final other = AppConfig.topic(name, env);
        if (other != topic) await _messaging.unsubscribeFromTopic(other);
      }
    } catch (e) {
      debugPrint('Failed to subscribe to update topic: $e');
    }
  }

  Future<void> _showLocalNotification(RemoteMessage message) async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
          'faithstream_notifications',
          'FaithStream Alerts',
          channelDescription: 'Important updates for your FaithStream account',
          importance: Importance.max,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        );
    const NotificationDetails platformDetails = NotificationDetails(
      android: androidDetails,
    );

    await _localNotifications.show(
      id: message.notification.hashCode,
      title: message.notification?.title,
      body: message.notification?.body,
      notificationDetails: platformDetails,
    );
  }

  Future<void> registerToken() async {
    try {
      final token = await _messaging.getToken();
      if (token != null) {
        debugPrint('FCM Token available, sending to backend...');
        await _apiClient.post(
          '/notifications/register-token',
          data: {'fcm_token': token},
        );
        debugPrint('FCM Token successfully registered with backend! ✅');
      }
    } catch (e) {
      debugPrint('Failed to register FCM token: $e');
    }
  }
}
