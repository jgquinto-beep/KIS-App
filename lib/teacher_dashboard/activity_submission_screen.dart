import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:kis_performance_tracker/components/components_barrel.dart';
import 'package:kis_performance_tracker/teacher_dashboard/check_submission_screen.dart';

class ActivitySubmissionsScreen extends StatelessWidget {
  final String sectionId;
  final String subjectId;
  final String activityId;
  final String title;

  const ActivitySubmissionsScreen({
    super.key,
    required this.sectionId,
    required this.subjectId,
    required this.activityId,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    final activityRef = FirebaseFirestore.instance
        .collection("Sections")
        .doc(sectionId)
        .collection("subjects")
        .doc(subjectId)
        .collection("Activities")
        .doc(activityId);

    final submissionsRef = activityRef.collection("Submissions");

    return DefaultTabController(
      length: 2,
      child: teacher_custom_scaffold(
        title: title,
        bodyContent: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          future: activityRef.get(),
          builder: (context, actSnap) {
            if (!actSnap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final activityData = actSnap.data!.data() ?? {};
            final deadlineTs = activityData['deadline'] as Timestamp?;
            final deadline = deadlineTs?.toDate();

            return Column(
              children: [
                Container(
                  margin: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: Colors.indigo),
                  ),
                  child: const TabBar(
                    labelColor: Colors.white,
                    unselectedLabelColor: Colors.indigo,
                    indicator: BoxDecoration(
                      color: Colors.indigo,
                      borderRadius: BorderRadius.all(Radius.circular(30)),
                    ),
                    tabs: [Tab(text: "Ungraded"), Tab(text: "Graded")],
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _SubmissionsList(
                        sectionId: sectionId,
                        subjectId: subjectId,
                        activityId: activityId,
                        submissionsRef: submissionsRef,
                        showGraded: false,
                        deadline: deadline,
                      ),
                      _SubmissionsList(
                        sectionId: sectionId,
                        subjectId: subjectId,
                        activityId: activityId,
                        submissionsRef: submissionsRef,
                        showGraded: true,
                        deadline: deadline,
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SubmissionsList extends StatelessWidget {
  final String sectionId;
  final String subjectId;
  final String activityId;
  final CollectionReference submissionsRef;
  final bool showGraded;
  final DateTime? deadline;

  const _SubmissionsList({
    required this.submissionsRef,
    required this.showGraded,
    required this.sectionId,
    required this.subjectId,
    required this.activityId,
    required this.deadline,
  });

  @override
  Widget build(BuildContext context) {
    // Pull roster from Sections/{sectionId}.students array (cached)
    final sectionDocRef = FirebaseFirestore.instance
        .collection("Sections")
        .doc(sectionId);

    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: sectionDocRef.get(),
      builder: (context, sectionSnap) {
        if (!sectionSnap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final sectionData = sectionSnap.data!.data() ?? {};
        final students =
            (sectionData['students'] as List<dynamic>? ?? [])
                .cast<Map<String, dynamic>>();

        return StreamBuilder<QuerySnapshot>(
          stream: submissionsRef.snapshots(),
          builder: (context, subSnap) {
            if (!subSnap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final submissionMap = <String, Map<String, dynamic>>{
              for (final d in subSnap.data!.docs)
                d.id: d.data() as Map<String, dynamic>,
            };

            // Filter by graded/ungraded with full roster awareness
            final filtered =
                students.where((student) {
                  final lrn = (student['lrn'] ?? '').toString();
                  final submission = submissionMap[lrn];
                  final isGraded = submission?['score'] != null;

                  // Ungraded includes: no submission OR submission with null score
                  return showGraded ? isGraded : !isGraded;
                }).toList();

            if (filtered.isEmpty) {
              return Center(
                child: Text(
                  showGraded
                      ? "No graded submissions."
                      : "No ungraded submissions.",
                ),
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: filtered.length,
              itemBuilder: (context, index) {
                final student = filtered[index];
                final lrn = (student['lrn'] ?? '').toString();
                final studentName = (student['name'] ?? lrn).toString();

                final submission = submissionMap[lrn];
                final fileUrl = submission?['fileUrl'] ?? '';
                final score = submission?['score'];
                final submittedAt =
                    (submission?['submittedAt'] as Timestamp?)?.toDate();

                final submittedText =
                    submittedAt != null
                        ? "Submitted: ${DateFormat('MMM d, h:mm a').format(submittedAt)}"
                        : "No submission yet";

                final isMissed =
                    deadline != null &&
                    DateTime.now().isAfter(deadline!) &&
                    submittedAt == null;

                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: ListTile(
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            studentName,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        if (isMissed)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.red.shade50,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.redAccent),
                            ),
                            child: const Text(
                              "Missed",
                              style: TextStyle(
                                color: Colors.redAccent,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                      ],
                    ),
                    subtitle: Text(submittedText),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (showGraded)
                          Text(
                            "Score: ${score ?? '-'}",
                            style: const TextStyle(
                              color: Colors.green,
                              fontWeight: FontWeight.bold,
                            ),
                          )
                        else
                          const Icon(Icons.chevron_right),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: "Reopen for this student",
                          icon: const Icon(
                            Icons.lock_open,
                            color: Colors.orange,
                          ),
                          onPressed: () async {
                            final confirm = await showDialog<bool>(
                              context: context,
                              builder:
                                  (_) => AlertDialog(
                                    title: const Text("Confirm reopen"),
                                    content: Text(
                                      "Allow $studentName to submit/update after the deadline?",
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed:
                                            () => Navigator.pop(context, false),
                                        child: const Text("Cancel"),
                                      ),
                                      ElevatedButton(
                                        onPressed:
                                            () => Navigator.pop(context, true),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.orange,
                                        ),
                                        child: const Text("Reopen"),
                                      ),
                                    ],
                                  ),
                            );
                            if (confirm != true) return;

                            final docRef = submissionsRef.doc(lrn);
                            final snap = await docRef.get();
                            if (!snap.exists) {
                              await docRef.set({
                                "studentName": studentName,
                                "fileUrl": "",
                                "textAnswer": "",
                                "submittedAt": null,
                                "score": null,
                                "locked": false, // reopen override
                              });
                            } else {
                              await docRef.update({"locked": false});
                            }
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  "Submission reopened for student",
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    // Make graded clickable/editable too
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (_) => CheckSubmissionScreen(
                                sectionId: sectionId,
                                subjectId: subjectId,
                                activityId: activityId,
                                studentLRN: lrn,
                                fileUrl: fileUrl,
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
    );
  }
}
