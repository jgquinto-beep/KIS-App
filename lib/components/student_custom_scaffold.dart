import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:kis_performance_tracker/auth/welcome_screen.dart';
import 'package:kis_performance_tracker/components/curved_header.dart';
import 'package:kis_performance_tracker/notifications/student_notification_bell.dart';
import 'package:kis_performance_tracker/student_dashboard/student_barrel.dart';
import 'package:kis_performance_tracker/student_dashboard/subject_screens/Mysubjects_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class student_custom_scaffold extends StatelessWidget {
  final String title;
  final Widget bodyContent;
  final FloatingActionButton? floatingActionButton;

  const student_custom_scaffold({
    super.key,
    required this.title,
    required this.bodyContent,
    this.floatingActionButton,
  });

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;

    return Scaffold(
      drawer: const SAppDrawer(),
      body: SafeArea(
        child: Stack(
          children: [
            // Background
            Positioned(
              top: topPadding,
              left: 0,
              right: 0,
              bottom: 0,
              child: Image.asset(
                'assets/images/BACKGROUND_1.png',
                fit: BoxFit.cover,
              ),
            ),
            Positioned(
              top: topPadding,
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                color: const Color.fromARGB(
                  255,
                  220,
                  126,
                  126,
                ).withOpacity(0.18),
              ),
            ),

            // Curved header
            Stack(
              children: [
                ClipPath(
                  clipper: CurvedHeaderClipper(),
                  child: Container(height: 140, color: Colors.green),
                ),
                Positioned(
                  top: 30,
                  left: 20,
                  child: Builder(
                    builder: (context) {
                      return IconButton(
                        icon: const Icon(
                          Icons.menu,
                          size: 30,
                          color: Colors.white,
                        ),
                        onPressed: () => Scaffold.of(context).openDrawer(),
                      );
                    },
                  ),
                ),
                Positioned(
                  top: 38,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),

                // Notification Bell instead of logo
                Positioned(
                  top: 34,
                  right: 20,
                  child: const StudentNotificationBell(),
                ),
              ],
            ),

            // Page body content
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(top: 120), // below header
                child: bodyContent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SAppDrawer extends StatelessWidget {
  const SAppDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: Colors.white,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: const BoxDecoration(color: Colors.green),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: const [
                  CircleAvatar(
                    radius: 28,
                    backgroundImage: AssetImage('assets/images/KISLOGO.png'),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'KIS Tracker',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Dashboard
          ListTile(
            leading: const Icon(Icons.dashboard_customize_rounded),
            title: const Text('Dashboard'),
            onTap: () {
              Navigator.pop(context); // close drawer
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DashboardScreen()),
              );
            },
          ),

          // Profile
          ListTile(
            leading: const Icon(Icons.person),
            title: const Text('Profile'),
            onTap: () {
              Navigator.pop(context); // close drawer
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const StudentProfileScreen()),
              );
            },
          ),

          // Colleagues
          ListTile(
            leading: const Icon(Icons.group),
            title: const Text('Colleagues'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ColleaguesScreen()),
              );
            },
          ),

          //Subjects Screen
          ListTile(
            leading: const Icon(Icons.grid_view),
            title: const Text('Subjects'),
            onTap: () {
              Navigator.pop(context); // close drawer
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => MysubjectsScreen()),
              );
            },
          ),

          //Attendance Screen
          ListTile(
            leading: const Icon(Icons.calendar_today),
            title: const Text('Attendance'),
            onTap: () {
              Navigator.pop(context); // close drawer
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => AttendanceScreen()),
              );
            },
          ),

          //ScoresAndGradesScreen
          ListTile(
            leading: const Icon(Icons.assignment_turned_in),
            title: const Text('Scores And Grades'),
            onTap: () {
              Navigator.pop(context); // close drawer
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => ScoresAndGradesScreen()),
              );
            },
          ),

          //Performance Progress Screen
          ListTile(
            leading: const Icon(Icons.show_chart),
            title: const Text('Performance Progress'),
            onTap: () async {
              Navigator.pop(context); // close drawer

              final user = FirebaseAuth.instance.currentUser;
              if (user == null) return;

              final studentDoc =
                  await FirebaseFirestore.instance
                      .collection('Students')
                      .where('uid', isEqualTo: user.uid)
                      .limit(1)
                      .get();

              if (studentDoc.docs.isNotEmpty) {
                final data = studentDoc.docs.first.data();
                final lrn = studentDoc.docs.first.id;
                final sectionId = data['sectionId'];

                // Fetch the first subject under that section
                final subjSnap =
                    await FirebaseFirestore.instance
                        .collection('Sections')
                        .doc(sectionId)
                        .collection('Subjects')
                        .limit(1)
                        .get();

                if (subjSnap.docs.isNotEmpty) {
                  final subjectId = subjSnap.docs.first.id;

                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (_) => StudentPerformanceScreen(
                            sectionId: sectionId,
                            subjectId: subjectId,
                            studentLRN: lrn,
                          ),
                    ),
                  );
                }
              }
            },
          ),
          // Logout
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text(
              'Logout',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            onTap: () async {
              final shouldLogout = await showDialog<bool>(
                context: context,
                builder:
                    (context) => AlertDialog(
                      title: const Text("Confirm Logout"),
                      content: const Text("Are you sure you want to log out?"),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text("Cancel"),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text("Logout"),
                        ),
                      ],
                    ),
              );

              if (shouldLogout == true) {
                try {
                  final prefs = await SharedPreferences.getInstance();

                  final lrn = prefs.getString('lrn');
                  final section = prefs.getString('section');

                  FirebaseMessaging messaging = FirebaseMessaging.instance;
                  await messaging.unsubscribeFromTopic("section_$section");
                  await messaging.unsubscribeFromTopic("student_$lrn");

                  // Sign out
                  await FirebaseAuth.instance.signOut();

                  await prefs.clear();

                  if (context.mounted) {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const WelcomeScreen(onTap: null),
                      ),
                    );
                  }
                } catch (e) {
                  print("Error during logout: $e");
                }
              }
            },
          ),
        ],
      ),
    );
  }
}
