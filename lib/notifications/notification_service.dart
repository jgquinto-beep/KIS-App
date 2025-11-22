// lib/notifications/notification_service.dart
import 'dart:convert';
import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

// Background message handler must be a top-level function.
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  // No UI work here. Optionally log or write diagnostics.
  // Server already writes notification docs into Firestore, so app UI will pick them up.
}

class NotificationService {
  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  /// Call this in main() before runApp or early in app lifecycle.
  static Future<void> init() async {
    await Firebase.initializeApp();

    // Request notification permission for Android 13+
    if (Platform.isAndroid) {
      final status = await Permission.notification.request();
      if (!status.isGranted) {
        print("Notification permission denied on Android 13+");
      }
    }

    // Initialize flutter_local_notifications
    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings initSettings = InitializationSettings(
      android: androidSettings,
    );

    await flutterLocalNotificationsPlugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) async {
        final payload = response.payload;

        if (payload != null) {
          try {
            final data = jsonDecode(payload);
            NavigationIntentHandler.handleMessageData(data);
          } catch (e) {
            // Ignore malformed payload
          }
        }
      },
    );

    // Create default notification channel (Android 8+)
    if (Platform.isAndroid) {
      const channel = AndroidNotificationChannel(
        'default_channel',
        'Default Notifications',
        description: 'Used for important notifications',
        importance: Importance.high,
      );

      await flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(channel);
    }

    // Log FCM token (useful for debugging)
    final token = await _messaging.getToken();
    print("FCM token: $token");

    // Request permissions (iOS)
    await _messaging.requestPermission(alert: true, badge: true, sound: true);

    // Background handler
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // Foreground messages -> show a local notification
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final notification = message.notification;
      if (notification != null) {
        final android = AndroidNotificationDetails(
          'default_channel',
          'Default',
          importance: Importance.max,
          priority: Priority.high,
        );
        final details = NotificationDetails(android: android);
        flutterLocalNotificationsPlugin.show(
          notification.hashCode,
          notification.title,
          notification.body,
          details,
          payload: message.data.isNotEmpty ? jsonEncode(message.data) : null,
        );
      }
    });

    // When the user taps a notification and the app is opened from background/terminated
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      final data = message.data;
      NavigationIntentHandler.handleMessageData(data);
    });

    // Handle initial message if app was opened from terminated state
    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      NavigationIntentHandler.handleMessageData(initialMessage.data);
    }
  }

  // -----------------------------
  // Topic subscription helpers
  // -----------------------------
  static Future<void> subscribeToSection(String sectionId) async {
    if (sectionId.isEmpty) return;
    await _messaging.subscribeToTopic('section_$sectionId');
  }

  static Future<void> unsubscribeFromSection(String sectionId) async {
    if (sectionId.isEmpty) return;
    await _messaging.unsubscribeFromTopic('section_$sectionId');
  }

  static Future<void> subscribeToStudent(String lrn) async {
    if (lrn.isEmpty) return;
    await _messaging.subscribeToTopic('student_$lrn');
  }

  static Future<void> unsubscribeFromStudent(String lrn) async {
    if (lrn.isEmpty) return;
    await _messaging.unsubscribeFromTopic('student_$lrn');
  }

  static Future<void> subscribeToTeacher(String teacherId) async {
    if (teacherId.isEmpty) return;
    await _messaging.subscribeToTopic('teacher_$teacherId');
  }

  static Future<void> unsubscribeFromTeacher(String teacherId) async {
    if (teacherId.isEmpty) return;
    await _messaging.unsubscribeFromTopic('teacher_$teacherId');
  }

  static Future<void> subscribeToTeacherSection(String sectionId) async {
    if (sectionId.isEmpty) return;
    await _messaging.subscribeToTopic('teacher_section_$sectionId');
  }

  static Future<void> unsubscribeFromTeacherSection(String sectionId) async {
    if (sectionId.isEmpty) return;
    await _messaging.unsubscribeFromTopic('teacher_section_$sectionId');
  }
}

/// Helper to centralize navigation behavior when a notification is tapped.
/// This decouples the service from your Navigator.
class NavigationIntentHandler {
  static GlobalKey<NavigatorState>? navigatorKey;

  /// Call this from your main.dart and set the app's navigatorKey.
  static void setNavigatorKey(GlobalKey<NavigatorState> key) {
    navigatorKey = key;
  }

  /// Handle data payloads coming from FCM or local notification payloads.
  static void handleMessageData(Map<String, dynamic> data) {
    if (navigatorKey == null || navigatorKey!.currentState == null) return;
    final nav = navigatorKey!.currentState!;
    try {
      final kind = data['kind'] ?? data['type'] ?? '';
      final refId = data['refId'] ?? data['activityId'] ?? '';
      final sectionId = data['sectionId'] ?? '';
      if (kind == 'activity' ||
          kind == 'activity_created' ||
          kind == 'activity_updated' ||
          kind == 'deadline') {
        nav.pushNamed(
          '/activity',
          arguments: {'activityId': refId, 'sectionId': sectionId},
        );
      } else if (kind == 'graded' ||
          kind == 'submission' ||
          kind == 'updated' ||
          kind == 'reopened') {
        nav.pushNamed(
          '/submission',
          arguments: {'activityId': refId, 'lrn': data['lrn'] ?? ''},
        );
      } else {
        nav.pushNamed('/notifications');
      }
    } catch (e) {
      navigatorKey!.currentState!.pushNamed('/notifications');
    }
  }
}
