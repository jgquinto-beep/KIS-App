import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TeacherNotificationBell extends StatefulWidget {
  const TeacherNotificationBell({super.key});

  @override
  State<TeacherNotificationBell> createState() =>
      _TeacherNotificationBellState();
}

class _TeacherNotificationBellState extends State<TeacherNotificationBell> {
  String? teacherId;
  CollectionReference<Map<String, dynamic>>? notifRef;

  @override
  void initState() {
    super.initState();
    _loadTeacherAndSetPath();
  }

  Future<void> _loadTeacherAndSetPath() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString('employeeId'); // your saved teacher ID

    if (id != null && id.isNotEmpty) {
      setState(() {
        teacherId = id;
        notifRef = FirebaseFirestore.instance
            .collection('Teachers')
            .doc(id)
            .collection('Notifications');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // When loading, show empty bell
    if (notifRef == null) {
      return IconButton(
        icon: const Icon(Icons.notifications_none),
        onPressed: () {},
      );
    }

    return StreamBuilder<QuerySnapshot>(
      stream: notifRef!.where('read', isEqualTo: false).snapshots(),
      builder: (context, snapshot) {
        final unread = snapshot.hasData ? snapshot.data!.docs.length : 0;

        return Stack(
          clipBehavior: Clip.none,
          children: [
            IconButton(
              icon:
                  unread > 0
                      ? const Icon(Icons.notifications)
                      : const Icon(Icons.notifications_none),
              onPressed: () {
                if (teacherId == null) return;

                Navigator.pushNamed(
                  context,
                  '/notifications',
                  arguments: {'teacherId': teacherId, 'userType': 'teacher'},
                );
              },
            ),

            if (unread > 0)
              Positioned(
                right: 4,
                top: 6,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 18,
                    minHeight: 18,
                  ),
                  child: Text(
                    unread > 99 ? '99+' : '$unread',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
