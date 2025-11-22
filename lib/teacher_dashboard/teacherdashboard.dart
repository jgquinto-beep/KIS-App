import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:kis_performance_tracker/components/teacher_custom_scaffold.dart';
import 'package:kis_performance_tracker/teacher_dashboard/my_activities.dart';
import 'package:kis_performance_tracker/teacher_dashboard/my_modules.dart';
import 'package:kis_performance_tracker/teacher_dashboard/teacher_barrel.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TeacherDashboard extends StatefulWidget {
  const TeacherDashboard({super.key});

  @override
  State<TeacherDashboard> createState() => _TeacherDashboardState();
}

class _TeacherDashboardState extends State<TeacherDashboard> {
  final user = FirebaseAuth.instance.currentUser;
  Future<List<Map<String, dynamic>>>? _classesFuture;

  @override
  void initState() {
    super.initState();
    _classesFuture = _fetchHandledClasses();
  }

  Future<List<Map<String, dynamic>>> _fetchHandledClasses() async {
    final firestore = FirebaseFirestore.instance;
    final prefs = await SharedPreferences.getInstance();

    final employeeId = prefs.getString('employeeId');
    final teacherName = prefs.getString('name') ?? '—';
    final handledSections = prefs.getStringList('handled_sections') ?? [];
    final preferredSubjectId = prefs.getString(
      'subjectId',
    ); // teacher's subjectId (may exist)

    if (employeeId == null || handledSections.isEmpty) return [];

    final List<Map<String, dynamic>> classes = [];

    for (final sectionId in handledSections) {
      final sectionSnap =
          await firestore.collection("Sections").doc(sectionId).get();
      if (!sectionSnap.exists) continue;

      final sectionData = sectionSnap.data() ?? {};
      // weeklySchedule may not exist; handle gracefully
      final weeklyScheduleRaw = sectionData["weeklySchedule"];
      final Map<String, dynamic> weeklySchedule =
          (weeklyScheduleRaw is Map)
              ? Map<String, dynamic>.from(weeklyScheduleRaw)
              : {};

      final List<String> scheduleList = [];
      String? matchedSubjectId;

      // iterate days in stable order
      const dayOrder = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday'];
      for (final day in dayOrder) {
        final slotsRaw = weeklySchedule[day];
        if (slotsRaw == null) continue;
        final List slots = (slotsRaw is List) ? List.from(slotsRaw) : [];
        for (final dynamic slotDyn in slots) {
          if (slotDyn is! Map) continue;
          final slot = Map<String, dynamic>.from(slotDyn);

          final slotSubjectId = (slot['subjectId'] ?? '').toString();
          final slotTeacherId = (slot['teacherId'] ?? '').toString();
          final subjectName =
              (slot['subject'] ?? slotSubjectId.split('_').first ?? '—')
                  .toString();
          final startTime = (slot['startTime'] ?? '').toString();
          final endTime = (slot['endTime'] ?? '').toString();

          // include this slot if it belongs to this teacher (by teacherId),
          // OR it matches the teacher's saved subjectId (covers both data styles)
          final bool belongsToTeacher =
              (slotTeacherId.isNotEmpty && slotTeacherId == employeeId);
          final bool matchesPreferredSubject =
              (preferredSubjectId != null &&
                  slotSubjectId.isNotEmpty &&
                  slotSubjectId == preferredSubjectId);

          if (belongsToTeacher || matchesPreferredSubject) {
            matchedSubjectId ??=
                (slotSubjectId.isNotEmpty ? slotSubjectId : preferredSubjectId);
            scheduleList.add("$day: $subjectName ($startTime - $endTime)");
          }
        }
      }

      classes.add({
        "section": sectionId,
        "teacherName": teacherName,
        // subject field for display (friendly)
        "subject":
            (matchedSubjectId ?? preferredSubjectId)?.split("_").first ?? "—",
        // keep subjectId to pass into SectionDashboard when opening
        "subjectId": (matchedSubjectId ?? preferredSubjectId) ?? "",
        "schedule": scheduleList.isEmpty ? ["No schedule yet."] : scheduleList,
      });
    }

    // optional: stable ordering by section name
    classes.sort(
      (a, b) => (a['section'] as String).compareTo(b['section'] as String),
    );

    return classes;
  }

  @override
  Widget build(BuildContext context) {
    return teacher_custom_scaffold(
      title: "Dashboard",
      bodyContent: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Expanded(
                    child: _buildActionCard(
                      label: "Modules",
                      icon: Icons.menu_book_outlined,
                      color: Colors.indigo,
                      onTap:
                          () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => MyModules(),
                            ),
                          ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildActionCard(
                      label: "Activities",
                      icon: Icons.assignment_outlined,
                      color: Colors.orangeAccent,
                      onTap:
                          () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => MyActivities(),
                            ),
                          ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(18.0),
                  child: FutureBuilder<List<Map<String, dynamic>>>(
                    future: _classesFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (!snapshot.hasData || snapshot.data!.isEmpty) {
                        return const Center(
                          child: Text(
                            "No handled classes found.",
                            style: TextStyle(color: Colors.black54),
                          ),
                        );
                      }

                      final classList = snapshot.data!;
                      return ListView.builder(
                        physics: const BouncingScrollPhysics(),
                        itemCount: classList.length,
                        itemBuilder: (context, index) {
                          final item = classList[index];
                          return _buildClassCard(
                            subject: item['subject'],
                            section: item['section'],
                            teacher: item['teacherName'],
                            schedule: List<String>.from(item['schedule']),
                            onOpen: () {
                              final subjectIdToPass =
                                  (item['subjectId'] as String?) ?? '';
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder:
                                      (_) => SectionDashboard(
                                        sectionId: item['section'] as String,
                                        subjectId: subjectIdToPass,
                                      ),
                                ),
                              );
                            },
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      elevation: 3,
      borderRadius: BorderRadius.circular(16),
      color: Colors.white,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withOpacity(0.3), width: 1),
          ),
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: Column(
            children: [
              CircleAvatar(
                backgroundColor: color.withOpacity(0.15),
                radius: 24,
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: TextStyle(
                  color: Colors.blue.shade900,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildClassCard({
    required String subject,
    required String section,
    required String teacher,
    required List<String> schedule,
    required VoidCallback onOpen,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.indigo.shade50,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.indigo.shade200, width: 1),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(1, 2)),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          /// 🔹 Icon + Subject Row
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.indigo,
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
                  section,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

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
                backgroundColor: Colors.indigo,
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
