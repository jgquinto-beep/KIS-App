import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_downloader/flutter_downloader.dart';
import 'package:kis_performance_tracker/auth/login_or_register.dart';
import 'package:kis_performance_tracker/firebase_options.dart';
import 'package:kis_performance_tracker/notifications/notification_page.dart';
import 'package:kis_performance_tracker/notifications/notification_service.dart';
import 'package:kis_performance_tracker/student_dashboard/student_dashboard.dart';
import 'package:kis_performance_tracker/student_dashboard/subject_screens/quiz_module/ActivityViewer_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await FlutterDownloader.initialize(debug: true);

  // Init notification system
  await NotificationService.init();
  NavigationIntentHandler.setNavigatorKey(navigatorKey);

  // Listen for token refresh
  FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
    print('New FCM Token: $newToken');
    // Optionally send to backend
  });

  // Get initial token safely
  try {
    final token = await FirebaseMessaging.instance.getToken();
    print('Initial FCM Token: $token');
  } catch (e) {
    print('Error fetching FCM token: $e');
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KIS Tracker App',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,

      theme: ThemeData(
        useMaterial3: false,
        textTheme: const TextTheme(
          titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          titleMedium: TextStyle(fontSize: 16, color: Colors.black87),
          bodyMedium: TextStyle(fontSize: 14),
        ),
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: CupertinoPageTransitionsBuilder(),
            TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          },
        ),
      ),

      initialRoute: '/',

      routes: {
        '/': (context) => const LoginOrRegister(),

        '/notifications': (context) => const NotificationsPage(sectionId: null),

        '/activity': (ctx) {
          final args =
              ModalRoute.of(ctx)!.settings.arguments as Map<String, dynamic>?;
          return ActivityViewerScreen(
            activityId: args?['activityId'] ?? '',
            sectionId: args?['sectionId'] ?? '',
            subjectId: args?['subjectId'] ?? '',
          );
        },

        '/submission': (ctx) {
          final args =
              ModalRoute.of(ctx)!.settings.arguments as Map<String, dynamic>?;
          return ActivityViewerScreen(
            activityId: args?['activityId'] ?? '',
            sectionId: args?['sectionId'] ?? '',
            subjectId: args?['subjectId'] ?? '',
          );
        },
      },
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    final user = FirebaseAuth.instance.currentUser;
    return user != null && prefs.containsKey('lrn');
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: isLoggedIn(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return snapshot.data!
            ? const DashboardScreen()
            : const LoginOrRegister(); // ← keep using your existing login_or_register.dart
      },
    );
  }
}
