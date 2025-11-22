import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:kis_performance_tracker/teacher_dashboard/create_quiz.dart';
import 'package:kis_performance_tracker/teacher_dashboard/quiz_system/auto_quiz_generator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kis_performance_tracker/components/components_barrel.dart';
import 'package:kis_performance_tracker/teacher_dashboard/upload_activity.dart';
import 'package:intl/intl.dart';

class MyActivities extends StatefulWidget {
  const MyActivities({super.key});

  @override
  State<MyActivities> createState() => _MyActivitiesState();
}

class _MyActivitiesState extends State<MyActivities> {
  bool isLoading = true;
  late String employeeId;
  List<Map<String, dynamic>> activities = [];

  @override
  void initState() {
    super.initState();
    _loadActivities();
  }

  Future<void> _loadActivities() async {
    final prefs = await SharedPreferences.getInstance();
    employeeId = prefs.getString('employeeId') ?? '';

    if (employeeId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("No employee ID found. Please log in again."),
        ),
      );
      setState(() => isLoading = false);
      return;
    }

    final snapshot =
        await FirebaseFirestore.instance
            .collection('Teachers')
            .doc(employeeId)
            .collection('activities')
            .orderBy('uploadDate', descending: true)
            .get();

    setState(() {
      activities =
          snapshot.docs.map((doc) {
            final data = doc.data();
            data['id'] = doc.id;
            return data;
          }).toList();
      isLoading = false;
    });
  }

  Future<void> _confirmDelete(String activityId, String fileUrl) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text("Confirm Delete"),
            content: const Text(
              "Are you sure you want to delete this activity?",
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text("Cancel"),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: const Text("Delete"),
              ),
            ],
          ),
    );

    if (confirm == true) {
      try {
        final snap =
            await FirebaseFirestore.instance
                .collection('Teachers')
                .doc(employeeId)
                .collection('activities')
                .doc(activityId)
                .get();

        if (snap.exists) {
          final data = snap.data()!;
          final allowedSections = List<String>.from(
            data['allowed_sections'] ?? [],
          );
          final subjectId = data['subjectId'];

          if (subjectId != null && subjectId.toString().isNotEmpty) {
            for (final section in allowedSections) {
              await FirebaseFirestore.instance
                  .collection('Sections')
                  .doc(section)
                  .collection('subjects')
                  .doc(subjectId)
                  .collection('Activities')
                  .doc(activityId)
                  .delete()
                  .catchError((_) {});
            }
          }
        }

        await FirebaseFirestore.instance
            .collection('Teachers')
            .doc(employeeId)
            .collection('activities')
            .doc(activityId)
            .delete();

        await FirebaseStorage.instance.refFromURL(fileUrl).delete();

        setState(() {
          activities.removeWhere((a) => a['id'] == activityId);
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Activity deleted successfully.")),
        );
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to delete activity: $e")),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return teacher_custom_scaffold(
      title: "Activities",
      bodyContent:
          isLoading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                children: [
                  Expanded(
                    child:
                        activities.isEmpty
                            ? const Center(
                              child: Text(
                                "No activities uploaded yet.",
                                style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.black54,
                                ),
                              ),
                            )
                            : ListView.separated(
                              padding: const EdgeInsets.all(16),
                              itemCount: activities.length,
                              separatorBuilder:
                                  (_, __) => const SizedBox(height: 16),
                              itemBuilder: (context, index) {
                                final activity = activities[index];
                                final deadline =
                                    activity['deadline'] != null
                                        ? (activity['deadline'] as Timestamp)
                                            .toDate()
                                        : null;
                                final maxScore = activity['maxScore'] ?? 0;

                                return Card(
                                  elevation: 3,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Stack(
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              activity['title'] ?? '',
                                              style: const TextStyle(
                                                fontSize: 20,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.indigo,
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            if (activity['description'] != null)
                                              Text(activity['description']),
                                            const SizedBox(height: 6),
                                            if (deadline != null)
                                              Text(
                                                "Deadline: ${DateFormat('MMM dd, yyyy – hh:mm a').format(deadline)}",
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  color: Colors.redAccent,
                                                ),
                                              ),
                                            Text(
                                              "Max Score: $maxScore",
                                              style: const TextStyle(
                                                fontSize: 13,
                                                color: Colors.black87,
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            if (activity['fileUrl'] != null)
                                              GestureDetector(
                                                onTap: () {},
                                                child: Text(
                                                  activity['fileUrl'] != null
                                                      ? Uri.decodeFull(
                                                            activity['fileUrl'] // Decode the URL
                                                                .toString()
                                                                .split('o/')
                                                                .last,
                                                          ) // Get the part after 'o/' which includes the path
                                                          .split('?')
                                                          .first // Remove query parameters (after '?')
                                                          .split('/')
                                                          .last // Get the last part, which is the file name
                                                      : "No file",
                                                  style: const TextStyle(
                                                    color: Colors.grey,
                                                    decoration:
                                                        TextDecoration
                                                            .underline,
                                                  ),
                                                ),
                                              ),
                                            const SizedBox(height: 6),
                                            Text(
                                              "Uploaded: ${activity['uploadDate']?.toDate()?.toString().split('.')[0] ?? 'Unknown'}",
                                              style: const TextStyle(
                                                fontSize: 13,
                                                color: Colors.black54,
                                              ),
                                            ),
                                            if (activity['allowed_sections'] !=
                                                null)
                                              Wrap(
                                                spacing: 6,
                                                children:
                                                    List<String>.from(
                                                          activity['allowed_sections'],
                                                        )
                                                        .map(
                                                          (s) => Chip(
                                                            label: Text(s),
                                                            backgroundColor:
                                                                const Color(
                                                                  0xFF1E40AF,
                                                                ),
                                                            labelStyle:
                                                                const TextStyle(
                                                                  color:
                                                                      Colors
                                                                          .white,
                                                                ),
                                                          ),
                                                        )
                                                        .toList(),
                                              ),
                                            const SizedBox(height: 40),
                                          ],
                                        ),
                                      ),
                                      Positioned(
                                        bottom: 8,
                                        right: 8,
                                        child: Row(
                                          children: [
                                            IconButton(
                                              icon: const Icon(
                                                Icons.edit,
                                                color: Colors.blueAccent,
                                              ),
                                              onPressed: () {
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                    builder:
                                                        (_) => UploadActivity(
                                                          editMode: true,
                                                          activityId:
                                                              activity['id'],
                                                          existingData:
                                                              activity,
                                                        ),
                                                  ),
                                                ).then(
                                                  (_) => _loadActivities(),
                                                );
                                              },
                                            ),
                                            IconButton(
                                              icon: const Icon(
                                                Icons.delete,
                                                color: Colors.redAccent,
                                              ),
                                              onPressed:
                                                  () => _confirmDelete(
                                                    activity['id'],
                                                    activity['fileUrl'],
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: ElevatedButton.icon(
                      onPressed: () {
                        showModalBottomSheet(
                          context: context,
                          shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(24),
                            ),
                          ),
                          builder: (_) {
                            return Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    "Create Activity / Quiz",
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 20),

                                  // OPTION 1 — Create Activity
                                  ListTile(
                                    leading: const Icon(
                                      Icons.upload_file,
                                      color: Colors.indigo,
                                    ),
                                    title: const Text("Create Activity"),
                                    onTap: () {
                                      Navigator.pop(context);
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder:
                                              (_) => const UploadActivity(),
                                        ),
                                      ).then((_) => _loadActivities());
                                    },
                                  ),

                                  // OPTION 2 — Create Quiz (Manual Builder)
                                  ListTile(
                                    leading: const Icon(
                                      Icons.quiz,
                                      color: Colors.green,
                                    ),
                                    title: const Text("Create Quiz (Manual)"),
                                    onTap: () {
                                      Navigator.pop(context);
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => const CreateQuiz(),
                                        ),
                                      ).then((_) => _loadActivities());
                                    },
                                  ),

                                  // OPTION 3 — Auto Quiz Generator
                                  ListTile(
                                    leading: const Icon(
                                      Icons.auto_fix_high,
                                      color: Colors.orange,
                                    ),
                                    title: const Text(
                                      "Generate Quiz (OpenTrivia API)",
                                    ),
                                    onTap: () {
                                      Navigator.pop(context);
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder:
                                              (_) =>
                                                  const AutoQuizGeneratorPage(),
                                        ),
                                      ).then((_) => _loadActivities());
                                    },
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      },
                      icon: const Icon(Icons.add_circle_outline),
                      label: const Text("Create Activity / Quiz"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.indigo,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 20),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 3,
                        minimumSize: const Size.fromHeight(60),
                      ),
                    ),
                  ),
                ],
              ),
    );
  }
}
