import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({Key? key, required sectionId}) : super(key: key);

  @override
  _NotificationsPageState createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  CollectionReference<Map<String, dynamic>>? notifRef;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _loadPath();
  }

  Future<void> _loadPath() async {
    final prefs = await SharedPreferences.getInstance();

    final sectionId = prefs.getString('section');
    final teacherId = prefs.getString('employeeId');

    // Student
    if (sectionId != null && sectionId.isNotEmpty) {
      notifRef = FirebaseFirestore.instance
          .collection('Sections')
          .doc(sectionId)
          .collection('Notifications');
    }
    // Teacher fallback
    else if (teacherId != null && teacherId.isNotEmpty) {
      notifRef = FirebaseFirestore.instance
          .collection('Teachers')
          .doc(teacherId)
          .collection('Notifications');
    }

    setState(() => loading = false);
  }

  String pretty(Timestamp ts) {
    try {
      final dt = ts.toDate();
      return DateFormat('yyyy-MM-dd HH:mm').format(dt);
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (notifRef == null) {
      return const Scaffold(
        body: Center(child: Text("No notifications available.")),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: StreamBuilder<QuerySnapshot>(
        stream:
            notifRef!.orderBy('ts', descending: true).limit(200).snapshots(),
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(child: Text('Failed to load notifications'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snap.data!.docs;
          if (docs.isEmpty) {
            return const Center(child: Text('No notifications'));
          }

          return ListView.separated(
            itemCount: docs.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final doc = docs[i];
              final data = doc.data() as Map<String, dynamic>;

              return ListTile(
                title: Text(data['title'] ?? ''),
                subtitle: Text(data['body'] ?? ''),
              );
            },
          );
        },
      ),
    );
  }
}
