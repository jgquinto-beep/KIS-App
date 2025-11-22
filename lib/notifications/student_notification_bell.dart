import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StudentNotificationBell extends StatefulWidget {
  const StudentNotificationBell({super.key});

  @override
  _StudentNotificationBell createState() => _StudentNotificationBell();
}

class _StudentNotificationBell extends State<StudentNotificationBell> {
  String? sectionId;
  CollectionReference<Map<String, dynamic>>? notifRef;

  @override
  void initState() {
    super.initState();
    _loadSection();
  }

  Future<void> _loadSection() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString('section');

    if (id != null && id.isNotEmpty) {
      setState(() {
        sectionId = id;
        notifRef = FirebaseFirestore.instance
            .collection('Sections')
            .doc(id)
            .collection('Notifications');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Loading state:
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
                if (sectionId == null) return;

                Navigator.pushNamed(
                  context,
                  '/notifications',
                  arguments: {'sectionId': sectionId},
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
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
