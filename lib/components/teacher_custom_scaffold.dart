import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:kis_performance_tracker/auth/welcome_screen.dart';
import 'package:kis_performance_tracker/components/components_barrel.dart';
import 'package:kis_performance_tracker/notifications/teacher_notification_bell.dart';
import 'package:kis_performance_tracker/teacher_dashboard/my_activities.dart';
import 'package:kis_performance_tracker/teacher_dashboard/my_modules.dart';
import 'package:kis_performance_tracker/teacher_dashboard/teacher_barrel.dart';
import 'package:shared_preferences/shared_preferences.dart';

class teacher_custom_scaffold extends StatelessWidget {
  final String title;
  final Widget bodyContent;

  const teacher_custom_scaffold({
    super.key,
    required this.title,
    required this.bodyContent,
  });

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;

    return Scaffold(
      drawer: const TAppDrawer(), // ✅ Add your drawer here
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
                'assets/images/BACKGROUND_2.png',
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
                  child: Container(height: 150, color: Color(0xFF1E40AF)),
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
                      title, // 👈 dynamic title here
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 30,
                  right: 16,
                  child: const TeacherNotificationBell(),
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

//<-----------------------CUSTOM APP DRAWER---------------------->//

class TAppDrawer extends StatelessWidget {
  const TAppDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: Colors.white,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: const BoxDecoration(color: Color(0xFF1E40AF)),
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

          //taecher Dashboard
          ListTile(
            leading: const Icon(Icons.dashboard_customize_rounded),
            title: const Text('Dashboard'),
            onTap: () {
              Navigator.pop(context); // close drawer
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const TeacherDashboard()),
              );
            },
          ),

          //Teacher Profile
          ListTile(
            leading: const Icon(Icons.person),
            title: const Text('Profile'),
            onTap: () {
              Navigator.pop(context); // close drawer
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const TeacherProfile()),
              );
            },
          ),
          //Teacher Modules
          ListTile(
            leading: const Icon(Icons.book),
            title: const Text('My Modules'),
            onTap: () {
              Navigator.pop(context); // close drawer
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const MyModules()),
              );
            },
          ),
          //Teacher Activities
          ListTile(
            leading: const Icon(Icons.upload),
            title: const Text('My Activities'),
            onTap: () {
              Navigator.pop(context); // close drawer
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const MyActivities()),
              );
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

                  final teacherId = prefs.getString('employeeId');
                  final handledSections = prefs.getStringList(
                    'handled_sections',
                  );

                  FirebaseMessaging messaging = FirebaseMessaging.instance;

                  await messaging.unsubscribeFromTopic("teacher_$teacherId");

                  for (final sid in handledSections ?? []) {
                    await messaging.unsubscribeFromTopic(
                      "teacher_section_$sid",
                    );
                  }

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
