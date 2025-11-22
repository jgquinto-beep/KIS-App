import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kis_performance_tracker/components/teacher_custom_scaffold.dart';

class SectionGradesSummaryScreen extends StatefulWidget {
  final String sectionId;
  final String subjectId;

  const SectionGradesSummaryScreen({
    super.key,
    required this.sectionId,
    required this.subjectId,
  });

  @override
  State<SectionGradesSummaryScreen> createState() =>
      _SectionGradesSummaryScreenState();
}

class _SectionGradesSummaryScreenState
    extends State<SectionGradesSummaryScreen> {
  bool isLoading = true;
  List<String> activityTitles = [];
  List<Map<String, dynamic>> studentGrades = []; // { name, lrn, scores }
  Map<String, double> studentAverages = {};

  @override
  void initState() {
    super.initState();
    _fetchGrades();
  }

  Future<void> _fetchGrades() async {
    try {
      final firestore = FirebaseFirestore.instance;

      final activitiesSnap =
          await firestore
              .collection('Sections')
              .doc(widget.sectionId)
              .collection('subjects')
              .doc(widget.subjectId)
              .collection('Activities')
              .get();

      if (activitiesSnap.docs.isEmpty) {
        setState(() => isLoading = false);
        return;
      }

      final List<Map<String, dynamic>> activities =
          activitiesSnap.docs.map((doc) {
            final data = doc.data();
            return {
              "id": doc.id,
              "title": data['title'] ?? "Untitled",
              "maxScore": data['maxScore'] ?? 100,
            };
          }).toList();

      activityTitles = activities.map((a) => a['title'] as String).toList();

      final Map<String, Map<String, dynamic>> studentData = {};

      for (var activity in activities) {
        final submissionsSnap =
            await firestore
                .collection('Sections')
                .doc(widget.sectionId)
                .collection('subjects')
                .doc(widget.subjectId)
                .collection('Activities')
                .doc(activity['id'])
                .collection('Submissions')
                .get();

        for (var subDoc in submissionsSnap.docs) {
          final subData = subDoc.data();
          final lrn = subData['lrn'] ?? subDoc.id;
          final name =
              subData['studentName'] ?? lrn; // ✅ Always prefer student name
          final score = (subData['score'] ?? 0).toInt();

          studentData.putIfAbsent(
            lrn,
            () => {"name": name, "lrn": lrn, "scores": {}},
          );

          studentData[lrn]!["scores"][activity['title']] = score;
        }
      }

      // --- Compute averages ---
      final List<Map<String, dynamic>> table = [];
      final Map<String, double> averages = {};

      studentData.forEach((lrn, data) {
        final scores = Map<String, int>.from(data["scores"]);
        final avg =
            scores.isEmpty
                ? 0.0
                : scores.values.reduce((a, b) => a + b) / scores.length;
        averages[data["name"]] = avg;
        table.add({"name": data["name"], "lrn": lrn, "scores": scores});
      });

      if (mounted) {
        setState(() {
          studentGrades = table;
          studentAverages = averages;
          isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("⚠️ Error fetching grades: $e");
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<List<Map<String, dynamic>>> _fetchAttendanceSummary(
    String range,
  ) async {
    final firestore = FirebaseFirestore.instance;
    final now = DateTime.now();

    Duration duration;
    switch (range) {
      case '3days':
        duration = const Duration(days: 3);
        break;
      case '1week':
        duration = const Duration(days: 7);
        break;
      case 'month':
        duration = const Duration(days: 30);
        break;
      default:
        duration = const Duration(days: 1);
    }

    final startDate = now.subtract(duration);
    final startMonthId =
        "${startDate.year}-${startDate.month.toString().padLeft(2, '0')}";
    final endMonthId = "${now.year}-${now.month.toString().padLeft(2, '0')}";

    List<Map<String, dynamic>> studentsSummary = [];

    try {
      // Load attendance for both month ranges if they differ
      final monthsToFetch = {startMonthId, endMonthId};

      // Get all records per month
      Map<String, Map<String, dynamic>> combinedData = {};

      for (String monthId in monthsToFetch) {
        final monthSnap =
            await firestore
                .collection('Sections')
                .doc(widget.sectionId)
                .collection('subjects')
                .doc(widget.subjectId)
                .collection('AttendanceRecords')
                .doc(monthId)
                .get();

        if (monthSnap.exists) {
          final data = monthSnap.data()!;
          data.forEach((day, students) {
            if (int.tryParse(day) == null) return; // skip monthly totals
            final recordDate = DateTime(
              int.parse(monthId.split('-')[0]),
              int.parse(monthId.split('-')[1]),
              int.parse(day),
            );
            if (recordDate.isBefore(startDate) || recordDate.isAfter(now)) {
              return;
            }

            final Map<String, dynamic> studentMap = Map<String, dynamic>.from(
              students,
            );
            studentMap.forEach((lrn, info) {
              final name = info['name'] ?? lrn;
              final status = info['status'] ?? 'Absent';
              combinedData.putIfAbsent(
                lrn,
                () => {"name": name, "present": 0, "absent": 0, "late": 0},
              );
              if (status == "Present") combinedData[lrn]!["present"]++;
              if (status == "Absent") combinedData[lrn]!["absent"]++;
              if (status == "Late") combinedData[lrn]!["late"]++;
            });
          });
        }
      }

      studentsSummary = combinedData.values.toList();
    } catch (e) {
      debugPrint("⚠️ Error fetching attendance: $e");
    }

    return studentsSummary;
  }

  @override
  Widget build(BuildContext context) {
    return teacher_custom_scaffold(
      title: "Students Grades",
      bodyContent:
          isLoading
              ? const Center(child: CircularProgressIndicator())
              : LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: IntrinsicHeight(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // === GRADE SUMMARY TABLE ===
                            Container(
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(18),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.1),
                                    blurRadius: 6,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: const [
                                      Icon(
                                        Icons.table_chart,
                                        color: Colors.indigo,
                                      ),
                                      SizedBox(width: 8),
                                      Text(
                                        "Grade Summary",
                                        style: TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.indigo,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: DataTable(
                                      headingRowColor: WidgetStateProperty.all(
                                        Colors.indigo.shade50,
                                      ),
                                      border: TableBorder.all(
                                        color: Colors.grey.shade300,
                                        width: 0.8,
                                      ),
                                      columns: [
                                        const DataColumn(
                                          label: Text("Student"),
                                        ),
                                        ...activityTitles.map(
                                          (t) => DataColumn(label: Text(t)),
                                        ),
                                        const DataColumn(
                                          label: Text("Average"),
                                        ),
                                      ],
                                      rows:
                                          studentGrades.map((student) {
                                            final scores =
                                                Map<String, int>.from(
                                                  student["scores"],
                                                );
                                            final avg =
                                                scores.isEmpty
                                                    ? 0.0
                                                    : scores.values.reduce(
                                                          (a, b) => a + b,
                                                        ) /
                                                        scores.length;
                                            return DataRow(
                                              cells: [
                                                DataCell(Text(student["name"])),
                                                ...activityTitles.map((title) {
                                                  final score = scores[title];
                                                  return DataCell(
                                                    Text(
                                                      score != null
                                                          ? "$score"
                                                          : "-",
                                                      style: const TextStyle(
                                                        fontSize: 14,
                                                      ),
                                                    ),
                                                  );
                                                }),
                                                DataCell(
                                                  Text(
                                                    avg.toStringAsFixed(1),
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: Colors.indigo,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            );
                                          }).toList(),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 24),

                            // === ATTENDANCE SUMMARY TABLE ===
                            Container(
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(18),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.1),
                                    blurRadius: 6,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: const [
                                      Icon(
                                        Icons.event_available,
                                        color: Colors.indigo,
                                      ),
                                      SizedBox(width: 8),
                                      Text(
                                        "Attendance Summary",
                                        style: TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.indigo,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),

                                  // 🔹 FILTER BUTTONS (Today, 3 Days, 1 Week, Month)
                                  StatefulBuilder(
                                    builder: (context, setStateSB) {
                                      String selectedRange = 'today';
                                      List<String> options = [
                                        'today',
                                        '3days',
                                        '1week',
                                        'month',
                                      ];

                                      return Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Wrap(
                                            spacing: 8,
                                            children:
                                                options.map((opt) {
                                                  String label =
                                                      opt == 'today'
                                                          ? 'Today'
                                                          : opt == '3days'
                                                          ? 'Last 3 Days'
                                                          : opt == '1week'
                                                          ? 'Last 7 Days'
                                                          : 'Last 30 Days';
                                                  bool isSelected =
                                                      selectedRange == opt;
                                                  return ChoiceChip(
                                                    label: Text(label),
                                                    selected: isSelected,
                                                    selectedColor:
                                                        Colors.indigo,
                                                    labelStyle: TextStyle(
                                                      color:
                                                          isSelected
                                                              ? Colors.white
                                                              : Colors.indigo,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                    onSelected: (val) async {
                                                      if (val) {
                                                        setStateSB(
                                                          () =>
                                                              selectedRange =
                                                                  opt,
                                                        );
                                                        await _fetchAttendanceSummary(
                                                          opt,
                                                        );
                                                      }
                                                    },
                                                  );
                                                }).toList(),
                                          ),

                                          const SizedBox(height: 16),

                                          FutureBuilder<
                                            List<Map<String, dynamic>>
                                          >(
                                            future: _fetchAttendanceSummary(
                                              selectedRange,
                                            ),
                                            builder: (context, snapshot) {
                                              if (snapshot.connectionState ==
                                                  ConnectionState.waiting) {
                                                return const Padding(
                                                  padding: EdgeInsets.all(16),
                                                  child: Center(
                                                    child:
                                                        CircularProgressIndicator(),
                                                  ),
                                                );
                                              }

                                              if (!snapshot.hasData ||
                                                  snapshot.data!.isEmpty) {
                                                return const Padding(
                                                  padding: EdgeInsets.all(16),
                                                  child: Center(
                                                    child: Text(
                                                      "No attendance data found for this period.",
                                                      style: TextStyle(
                                                        color: Colors.grey,
                                                        fontStyle:
                                                            FontStyle.italic,
                                                      ),
                                                    ),
                                                  ),
                                                );
                                              }

                                              final data = snapshot.data!;
                                              return SingleChildScrollView(
                                                scrollDirection:
                                                    Axis.horizontal,
                                                child: DataTable(
                                                  headingRowColor:
                                                      WidgetStateProperty.all(
                                                        Colors.indigo.shade50,
                                                      ),
                                                  border: TableBorder.all(
                                                    color: Colors.grey.shade300,
                                                    width: 0.8,
                                                  ),
                                                  columns: const [
                                                    DataColumn(
                                                      label: Text("Student"),
                                                    ),
                                                    DataColumn(
                                                      label: Text("Present"),
                                                    ),
                                                    DataColumn(
                                                      label: Text("Absent"),
                                                    ),
                                                    DataColumn(
                                                      label: Text("Late"),
                                                    ),
                                                  ],
                                                  rows:
                                                      data.map((student) {
                                                        return DataRow(
                                                          cells: [
                                                            DataCell(
                                                              Text(
                                                                student['name'],
                                                              ),
                                                            ),
                                                            DataCell(
                                                              Text(
                                                                "${student['present']}",
                                                                style: const TextStyle(
                                                                  color:
                                                                      Colors
                                                                          .green,
                                                                ),
                                                              ),
                                                            ),
                                                            DataCell(
                                                              Text(
                                                                "${student['absent']}",
                                                                style: const TextStyle(
                                                                  color:
                                                                      Colors
                                                                          .red,
                                                                ),
                                                              ),
                                                            ),
                                                            DataCell(
                                                              Text(
                                                                "${student['late']}",
                                                                style: const TextStyle(
                                                                  color:
                                                                      Colors
                                                                          .orange,
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        );
                                                      }).toList(),
                                                ),
                                              );
                                            },
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 32),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
    );
  }
}
