import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:kis_performance_tracker/components/components_barrel.dart';
import 'package:kis_performance_tracker/teacher_dashboard/activity_submission_screen.dart';

class SectionActivities extends StatelessWidget {
  final String sectionId;
  final String subjectId;

  const SectionActivities({
    super.key,
    required this.sectionId,
    required this.subjectId,
  });

  @override
  Widget build(BuildContext context) {
    final activitiesRef = FirebaseFirestore.instance
        .collection("Sections")
        .doc(sectionId)
        .collection("subjects")
        .doc(subjectId)
        .collection("Activities");

    return teacher_custom_scaffold(
      title: "Activities ($sectionId)",
      bodyContent: StreamBuilder<QuerySnapshot>(
        stream: activitiesRef.orderBy("deadline", descending: true).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data!.docs;

          if (docs.isEmpty) {
            return const Center(child: Text("No activities uploaded yet."));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>;
              final activityId = docs[index].id;
              final title = data['title'] ?? 'Untitled';
              final deadline = (data['deadline'] as Timestamp?)?.toDate();
              final formattedDeadline =
                  deadline != null
                      ? DateFormat('MMM d, yyyy').format(deadline)
                      : 'No deadline';

              return StreamBuilder<QuerySnapshot>(
                stream:
                    activitiesRef
                        .doc(activityId)
                        .collection("Submissions")
                        .snapshots(),
                builder: (context, submissionSnap) {
                  final totalSubmissions =
                      submissionSnap.data?.docs.length ?? 0;
                  final gradedCount =
                      submissionSnap.data?.docs
                          .where((d) => (d.data() as Map)['score'] != null)
                          .length ??
                      0;

                  return Card(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    margin: const EdgeInsets.only(bottom: 14),
                    child: ListTile(
                      leading: const Icon(
                        Icons.assignment,
                        color: Colors.indigo,
                        size: 36,
                      ),
                      title: Text(
                        title,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text("Deadline: $formattedDeadline"),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            "$gradedCount / $totalSubmissions",
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.indigo,
                            ),
                          ),
                          const Text("Check Status"),
                        ],
                      ),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder:
                                (_) => ActivitySubmissionsScreen(
                                  sectionId: sectionId,
                                  subjectId: subjectId,
                                  activityId: activityId,
                                  title: title,
                                ),
                          ),
                        );
                      },
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
