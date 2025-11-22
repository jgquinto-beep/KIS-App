import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:kis_performance_tracker/components/components_barrel.dart';
import 'package:kis_performance_tracker/teacher_dashboard/section_activities.dart';
import 'package:kis_performance_tracker/teacher_dashboard/attendance_module.dart';
import 'package:kis_performance_tracker/teacher_dashboard/section_grades_summary.dart';
import 'package:kis_performance_tracker/teacher_dashboard/section_modules.dart';
import 'package:kis_performance_tracker/teacher_dashboard/section_schedule.dart';
import 'package:kis_performance_tracker/teacher_dashboard/student_list.dart';

class SectionDashboard extends StatefulWidget {
  final String sectionId;
  final String subjectId;

  const SectionDashboard({
    super.key,
    required this.sectionId,
    required this.subjectId,
  });

  @override
  State<SectionDashboard> createState() => _SectionDashboardState();
}

class _SectionDashboardState extends State<SectionDashboard> {
  int totalStudents = 0;
  int presentToday = 0;
  String todaySchedule = "—";
  String tomorrowSchedule = "—";
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchSectionData();
  }

  Future<void> _fetchSectionData() async {
    try {
      final firestore = FirebaseFirestore.instance;

      // Get section document
      final sectionDoc =
          await firestore.collection('Sections').doc(widget.sectionId).get();

      if (sectionDoc.exists) {
        final data = sectionDoc.data()!;
        final students = List<Map<String, dynamic>>.from(
          data['students'] ?? [],
        );
        totalStudents = students.length;

        // --- Get Schedule ---
        final weeklySchedule = Map<String, dynamic>.from(
          data['weeklySchedule'] ?? {},
        );
        final todayName = DateFormat('EEEE').format(DateTime.now());
        final tomorrowName = DateFormat(
          'EEEE',
        ).format(DateTime.now().add(const Duration(days: 1)));

        if (weeklySchedule[todayName] != null) {
          final todayEntries = List<Map<String, dynamic>>.from(
            weeklySchedule[todayName],
          );
          final subjectEntry = todayEntries.firstWhere(
            (entry) => entry['subjectId'] == widget.subjectId,
            orElse: () => {},
          );
          if (subjectEntry.isNotEmpty) {
            todaySchedule =
                "${subjectEntry['startTime']} - ${subjectEntry['endTime']}";
          }
        }

        if (weeklySchedule[tomorrowName] != null) {
          final tomorrowEntries = List<Map<String, dynamic>>.from(
            weeklySchedule[tomorrowName],
          );
          final subjectEntry = tomorrowEntries.firstWhere(
            (entry) => entry['subjectId'] == widget.subjectId,
            orElse: () => {},
          );
          if (subjectEntry.isNotEmpty) {
            tomorrowSchedule =
                "${subjectEntry['startTime']} - ${subjectEntry['endTime']}";
          }
        }

        // --- Get Attendance for Today ---
        final now = DateTime.now();
        final monthId = "${now.year}-${now.month.toString().padLeft(2, '0')}";
        final dayKey = now.day.toString();

        final attendanceDoc =
            await firestore
                .collection('Sections')
                .doc(widget.sectionId)
                .collection('subjects')
                .doc(widget.subjectId)
                .collection('AttendanceRecords')
                .doc(monthId)
                .get();

        if (attendanceDoc.exists) {
          final attendanceData = attendanceDoc.data()!;
          if (attendanceData.containsKey(dayKey)) {
            final Map<String, dynamic> todayMap = Map<String, dynamic>.from(
              attendanceData[dayKey],
            );
            presentToday =
                todayMap.values.where((v) => v['status'] == 'Present').length;
          }
        }
      }
    } catch (e) {
      debugPrint("⚠️ Error fetching section data: $e");
    }

    if (mounted) {
      setState(() {
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const Color headerBlue = Color(0xFF1565C0);
    const Color white = Colors.white;

    final firestore = FirebaseFirestore.instance;

    // Stream for Section document (includes weeklySchedule + students)
    final sectionStream =
        firestore.collection('Sections').doc(widget.sectionId).snapshots();

    // Stream for attendance of current month
    final now = DateTime.now();
    final monthId = "${now.year}-${now.month.toString().padLeft(2, '0')}";
    final attendanceStream =
        firestore
            .collection('Sections')
            .doc(widget.sectionId)
            .collection('subjects')
            .doc(widget.subjectId)
            .collection('AttendanceRecords')
            .doc(monthId)
            .snapshots();

    return teacher_custom_scaffold(
      title: widget.sectionId,
      bodyContent: SafeArea(
        child: StreamBuilder<DocumentSnapshot>(
          stream: sectionStream,
          builder: (context, sectionSnap) {
            if (!sectionSnap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final sectionData =
                sectionSnap.data!.data() as Map<String, dynamic>? ?? {};
            final students = List<Map<String, dynamic>>.from(
              sectionData['students'] ?? [],
            );
            final totalStudents = students.length;

            final weeklySchedule = Map<String, dynamic>.from(
              sectionData['weeklySchedule'] ?? {},
            );
            final todayName = DateFormat('EEEE').format(DateTime.now());
            final tomorrowName = DateFormat(
              'EEEE',
            ).format(DateTime.now().add(const Duration(days: 1)));

            String todaySchedule = "—";
            String tomorrowSchedule = "—";

            // --- get today's and tomorrow's schedule ---
            for (final day in [todayName, tomorrowName]) {
              final entries = List<Map<String, dynamic>>.from(
                weeklySchedule[day] ?? [],
              );
              final subjectEntry = entries.firstWhere(
                (entry) => entry['subjectId'] == widget.subjectId,
                orElse: () => {},
              );
              if (subjectEntry.isNotEmpty) {
                final time =
                    "${subjectEntry['startTime']} - ${subjectEntry['endTime']}";
                if (day == todayName) todaySchedule = time;
                if (day == tomorrowName) tomorrowSchedule = time;
              }
            }

            return StreamBuilder<DocumentSnapshot>(
              stream: attendanceStream,
              builder: (context, attSnap) {
                int presentToday = 0;

                if (attSnap.hasData && attSnap.data!.exists) {
                  final data = attSnap.data!.data() as Map<String, dynamic>;
                  final dayKey = DateTime.now().day.toString();
                  if (data.containsKey(dayKey)) {
                    final Map<String, dynamic> todayMap =
                        Map<String, dynamic>.from(data[dayKey]);
                    presentToday =
                        todayMap.values
                            .where((v) => v['status'] == 'Present')
                            .length;
                  }
                }

                // --- MENU ITEMS ---
                final List<Map<String, dynamic>> menuItems = [
                  {
                    "icon": Icons.groups,
                    "label": "Attendance",
                    "screen": AttendanceModule(
                      sectionId: widget.sectionId,
                      subjectId: widget.subjectId,
                    ),
                  },
                  {
                    "icon": Icons.person,
                    "label": "Students",
                    "screen": StudentList(sectionId: widget.sectionId),
                  },
                  {
                    "icon": Icons.person,
                    "label": "Section Summary",
                    "screen": SectionGradesSummaryScreen(
                      sectionId: widget.sectionId,
                      subjectId: widget.subjectId,
                    ),
                  },
                  {
                    "icon": Icons.show_chart,
                    "label": "Student Progress",
                    "screen": StudentList(sectionId: widget.sectionId),
                  },
                  {
                    "icon": Icons.schedule,
                    "label": "Schedule",
                    "screen": SectionSchedule(
                      sectionId: widget.sectionId,
                      subjectId: widget.subjectId,
                    ),
                  },
                  {
                    "icon": Icons.menu_book,
                    "label": "Learning Materials",
                    "screen": SectionModules(
                      sectionId: widget.sectionId,
                      subjectId: widget.subjectId,
                    ),
                  },
                  {
                    "icon": Icons.upload_file,
                    "label": "Activities",
                    "screen": SectionActivities(
                      sectionId: widget.sectionId,
                      subjectId: widget.subjectId,
                    ),
                  },
                ];

                return Column(
                  children: [
                    // --- STATUS CARD ---
                    Card(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 4,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const CircleAvatar(
                              radius: 28,
                              backgroundColor: Colors.grey,
                              child: Icon(
                                Icons.class_,
                                size: 32,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.sectionId,
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Schedule:',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text('Today: $todaySchedule'),
                                  Text('Tomorrow: $tomorrowSchedule'),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                const Text(
                                  'Attendance Status',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.black54,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  '$presentToday / $totalStudents',
                                  style: const TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    // --- MENU GRID ---
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: GridView.builder(
                          itemCount: menuItems.length,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                childAspectRatio: 1.1,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                              ),
                          itemBuilder: (context, index) {
                            final item = menuItems[index];
                            return InkWell(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => item["screen"],
                                  ),
                                );
                              },
                              child: Container(
                                decoration: BoxDecoration(
                                  color: white,
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.1),
                                      blurRadius: 4,
                                      offset: const Offset(2, 2),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      item["icon"],
                                      color: headerBlue,
                                      size: 40,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      item["label"],
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: Colors.black87,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}
