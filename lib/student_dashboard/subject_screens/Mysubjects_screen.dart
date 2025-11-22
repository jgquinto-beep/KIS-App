import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kis_performance_tracker/components/components_barrel.dart';
import 'package:kis_performance_tracker/student_dashboard/subject_screens/subject_screen.dart';

class MysubjectsScreen extends StatefulWidget {
  const MysubjectsScreen({super.key});

  @override
  State<MysubjectsScreen> createState() => _MysubjectsScreenState();
}

class _MysubjectsScreenState extends State<MysubjectsScreen> {
  String? lrn;
  String? sectionId;
  String? uid;

  late Future<List<Map<String, dynamic>>> _subjectsFuture;

  @override
  void initState() {
    super.initState();
    _subjectsFuture = _loadAndFetchSubjects();
  }

  Future<List<Map<String, dynamic>>> _loadAndFetchSubjects() async {
    final prefs = await SharedPreferences.getInstance();
    lrn = prefs.getString('lrn');
    sectionId = prefs.getString('section');
    uid = prefs.getString('uid');

    if (uid == null || sectionId == null) {
      throw Exception("No user logged in or missing section data");
    }

    return fetchSubjects();
  }

  Future<List<Map<String, dynamic>>> fetchSubjects() async {
    final firestore = FirebaseFirestore.instance;

    final studentQuery =
        await firestore
            .collection("Students")
            .where("uid", isEqualTo: uid)
            .limit(1)
            .get();

    if (studentQuery.docs.isEmpty) {
      throw Exception("Student not found for uid: $uid");
    }

    final studentData = studentQuery.docs.first.data();
    final studentSectionId = studentData["section"];

    final subjectsSnap =
        await firestore
            .collection("Sections")
            .doc(studentSectionId)
            .collection("subjects")
            .get();

    final sectionSnap =
        await firestore.collection("Sections").doc(studentSectionId).get();

    final sectionData = sectionSnap.data();
    if (sectionData == null) {
      throw Exception("Section data not found for id: $studentSectionId");
    }

    final weeklySchedule = Map<String, dynamic>.from(
      sectionData["weeklySchedule"] ?? {},
    );

    final List<Map<String, dynamic>> subjectCards = [];

    for (final doc in subjectsSnap.docs) {
      final subjectId = doc.id;
      final subjectData = doc.data();
      final teacherName = subjectData["teacherName"] ?? "—";

      final List<String> scheduleList = [];

      weeklySchedule.forEach((day, slots) {
        for (final slot in List.from(slots)) {
          final slotSubjectId = slot["subjectId"] ?? "";
          if (slotSubjectId != subjectId) continue;

          final startTime = slot["startTime"] ?? "";
          final endTime = slot["endTime"] ?? "";

          scheduleList.add("$day: $startTime - $endTime");
        }
      });

      if (scheduleList.isNotEmpty) {
        subjectCards.add({
          "subject": subjectId.split("_").first, // safer than split("_")
          "section": studentSectionId,
          "teacher": teacherName,
          "schedule": scheduleList,
          "screen": SubjectScreen(
            sectionId: studentSectionId,
            subjectId: subjectId,
          ),
        });
      }
    }

    return subjectCards;
  }

  @override
  Widget build(BuildContext context) {
    return student_custom_scaffold(
      title: "Subjects",
      bodyContent: FutureBuilder<List<Map<String, dynamic>>>(
        future: _subjectsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text("Error: ${snapshot.error}"));
          }

          final subjects = snapshot.data ?? [];
          if (subjects.isEmpty) {
            return const Center(
              child: Text(
                "No subjects found.",
                style: TextStyle(color: Colors.black54),
              ),
            );
          }

          return Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(18.0),
              child: ListView.builder(
                physics: const BouncingScrollPhysics(),
                itemCount: subjects.length,
                itemBuilder: (context, index) {
                  final item = subjects[index];
                  return SubjectCard(
                    subject: item['subject'],
                    teacher: item['teacher'],
                    schedule: List<String>.from(item['schedule']),
                    onOpen:
                        () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => item['screen']),
                        ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

class SubjectCard extends StatelessWidget {
  final String subject;
  final String teacher;
  final List<String> schedule;
  final VoidCallback onOpen;

  const SubjectCard({
    super.key,
    required this.subject,
    required this.teacher,
    required this.schedule,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.green.shade200, width: 1),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(1, 2)),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          /// 🔹 Icon + Section Row
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.green,
                ),
                child: const Icon(
                  Icons.menu_book,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  subject,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          /// 🔹 Subject + Teacher
          Text(
            teacher,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 8),

          /// 🔹 Schedule List
          ...schedule.map(
            (s) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(s, style: const TextStyle(color: Colors.black45)),
            ),
          ),

          const SizedBox(height: 12),
          Center(
            child: ElevatedButton(
              onPressed: onOpen,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 36,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
              ),
              child: const Text(
                "Open Class",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
