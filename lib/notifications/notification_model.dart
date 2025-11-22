// lib/notifications/notification_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class AppNotification {
  final String id;
  final String title;
  final String body;
  final String kind;
  final String refId;
  final String teacherId;
  final Timestamp ts;
  final bool read;

  AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.kind,
    required this.refId,
    required this.teacherId,
    required this.ts,
    required this.read,
  });

  factory AppNotification.fromDoc(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return AppNotification(
      id: doc.id,
      title: d['title'] ?? '',
      body: d['description'] ?? d['body'] ?? '',
      kind: d['kind'] ?? '',
      refId: d['refId'] ?? '',
      teacherId: d['teacherId'] ?? '',
      ts: d['ts'] ?? Timestamp.now(),
      read: d['read'] ?? false,
    );
  }
}
