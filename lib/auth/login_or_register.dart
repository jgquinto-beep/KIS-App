import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kis_performance_tracker/auth/auth_barrel.dart';
import 'package:kis_performance_tracker/student_dashboard/student_dashboard.dart';
import 'package:kis_performance_tracker/teacher_dashboard/teacherdashboard.dart';

class LoginOrRegister extends StatefulWidget {
  const LoginOrRegister({super.key});

  @override
  State<LoginOrRegister> createState() => _LoginOrRegisterState();
}

class _LoginOrRegisterState extends State<LoginOrRegister> {
  bool showWelcomeScreen = true;
  bool isLoading = false;
  Widget? nextScreen;

  void togglePages() {
    setState(() {
      showWelcomeScreen = !showWelcomeScreen;
    });
  }

  Future<Widget> _determineDashboard(User user) async {
    final firestore = FirebaseFirestore.instance;

    // First try to find user in Students by uid
    QuerySnapshot studentQuery =
        await firestore
            .collection("Students")
            .where('uid', isEqualTo: user.uid)
            .limit(1)
            .get();

    if (studentQuery.docs.isNotEmpty) {
      return const DashboardScreen();
    }

    // Then try Teachers by uid
    QuerySnapshot teacherQuery =
        await firestore
            .collection("Teachers")
            .where('uid', isEqualTo: user.uid)
            .limit(1)
            .get();

    if (teacherQuery.docs.isNotEmpty) {
      return const TeacherDashboard();
    }

    // If not found in either, fallback to WelcomeScreen or show error
    return WelcomeScreen(onTap: togglePages);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // While waiting for auth state
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasData && snapshot.data != null) {
          // Authenticated user present, find their role and route accordingly
          return FutureBuilder<Widget>(
            future: _determineDashboard(snapshot.data!),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }

              if (snapshot.hasData) {
                return snapshot.data!;
              }

              // Fallback in case something goes wrong
              return const WelcomeScreen(onTap: null);
            },
          );
        } else {
          // User not signed in: show login or register
          return showWelcomeScreen
              ? WelcomeScreen(onTap: togglePages)
              : RegisterScreen(onTap: togglePages);
        }
      },
    );
  }
}
