import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:kis_performance_tracker/components/student_custom_scaffold.dart';

class StudentPerformanceScreen extends StatefulWidget {
  final String sectionId;
  final String subjectId;
  final String studentLRN;

  const StudentPerformanceScreen({
    super.key,
    required this.sectionId,
    required this.subjectId,
    required this.studentLRN,
  });

  @override
  State<StudentPerformanceScreen> createState() =>
      _StudentPerformanceScreenState();
}

class _StudentPerformanceScreenState extends State<StudentPerformanceScreen> {
  bool isLoading = true;
  List<Map<String, dynamic>> activityData = [];
  double overallAverage = 0;

  @override
  void initState() {
    super.initState();
    _fetchStudentPerformance();
  }

  Future<void> _fetchStudentPerformance() async {
    try {
      final firestore = FirebaseFirestore.instance;

      final activitiesSnap =
          await firestore
              .collection("Sections")
              .doc(widget.sectionId)
              .collection("subjects")
              .doc(widget.subjectId)
              .collection("Activities")
              .get();

      List<Map<String, dynamic>> data = [];

      for (var activityDoc in activitiesSnap.docs) {
        final activity = activityDoc.data();
        final activityId = activityDoc.id;

        final submissionSnap =
            await firestore
                .collection("Sections")
                .doc(widget.sectionId)
                .collection("subjects")
                .doc(widget.subjectId)
                .collection("Activities")
                .doc(activityId)
                .collection("Submissions")
                .doc(widget.studentLRN)
                .get();

        if (submissionSnap.exists) {
          final submission = submissionSnap.data()!;
          final score = (submission['score'] ?? 0).toDouble();
          final totalScore = (activity['totalScore'] ?? 100).toDouble();

          data.add({
            'title': activity['title'] ?? 'Untitled',
            'type': (activity['type'] ?? 'activity').toString(),
            'score': score,
            'outOf': totalScore,
          });
        }
      }

      double avg = 0;
      if (data.isNotEmpty) {
        final totalPercent = data.fold<double>(
          0,
          (prev, curr) => prev + ((curr['score'] / curr['outOf']) * 100),
        );
        avg = totalPercent / data.length;
      }

      if (mounted) {
        setState(() {
          activityData = data;
          overallAverage = avg;
          isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("⚠️ Error fetching student performance: $e");
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return student_custom_scaffold(
      title: "My Performance",
      bodyContent:
          isLoading
              ? const Center(child: CircularProgressIndicator())
              : LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // === ACTIVITY SUMMARY ===
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.05),
                                    blurRadius: 6,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    "Activity Summary",
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.green,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  if (activityData.isEmpty)
                                    SizedBox(
                                      height: constraints.maxHeight * 0.3,
                                      child: const Center(
                                        child: Text(
                                          "No submissions found yet.",
                                          style: TextStyle(color: Colors.grey),
                                        ),
                                      ),
                                    )
                                  else
                                    SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: DataTable(
                                        headingRowColor:
                                            WidgetStateProperty.all(
                                              Colors.green.shade50,
                                            ),
                                        border: TableBorder.all(
                                          color: Colors.grey.shade300,
                                        ),
                                        columns: const [
                                          DataColumn(label: Text("Title")),
                                          DataColumn(label: Text("Type")),
                                          DataColumn(label: Text("Score")),
                                          DataColumn(label: Text("Out of")),
                                          DataColumn(label: Text("%")),
                                        ],
                                        rows:
                                            activityData.map((a) {
                                              final percent =
                                                  (a['score'] / a['outOf']) *
                                                  100;
                                              return DataRow(
                                                cells: [
                                                  DataCell(Text(a['title'])),
                                                  DataCell(Text(a['type'])),
                                                  DataCell(
                                                    Text(
                                                      a['score']
                                                          .toStringAsFixed(1),
                                                    ),
                                                  ),
                                                  DataCell(
                                                    Text(
                                                      a['outOf']
                                                          .toStringAsFixed(0),
                                                    ),
                                                  ),
                                                  DataCell(
                                                    Text(
                                                      "${percent.toStringAsFixed(1)}%",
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

                            const SizedBox(height: 20),

                            // === CHART ===
                            if (activityData.isNotEmpty)
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.05),
                                      blurRadius: 6,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      "Performance Chart",
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.green,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    SizedBox(
                                      height: 280,
                                      child: BarChart(
                                        BarChartData(
                                          alignment:
                                              BarChartAlignment.spaceEvenly,
                                          maxY: 100,
                                          borderData: FlBorderData(show: false),
                                          gridData: FlGridData(show: true),
                                          titlesData: FlTitlesData(
                                            leftTitles: AxisTitles(
                                              sideTitles: SideTitles(
                                                showTitles: true,
                                                interval: 20,
                                                reservedSize: 28,
                                                getTitlesWidget:
                                                    (value, _) => Text(
                                                      "${value.toInt()}",
                                                    ),
                                              ),
                                            ),
                                            bottomTitles: AxisTitles(
                                              sideTitles: SideTitles(
                                                showTitles: true,
                                                getTitlesWidget: (value, _) {
                                                  final index = value.toInt();
                                                  if (index < 0 ||
                                                      index >=
                                                          activityData.length) {
                                                    return const SizedBox.shrink();
                                                  }
                                                  final title =
                                                      activityData[index]['title'];
                                                  return Transform.rotate(
                                                    angle: -0.5,
                                                    child: Text(
                                                      title.length > 8
                                                          ? title.substring(
                                                            0,
                                                            8,
                                                          )
                                                          : title,
                                                      style: const TextStyle(
                                                        fontSize: 10,
                                                      ),
                                                    ),
                                                  );
                                                },
                                              ),
                                            ),
                                          ),
                                          barGroups: List.generate(
                                            activityData.length,
                                            (i) {
                                              final percent =
                                                  (activityData[i]['score'] /
                                                      activityData[i]['outOf']) *
                                                  100;
                                              return BarChartGroupData(
                                                x: i,
                                                barRods: [
                                                  BarChartRodData(
                                                    toY: percent.clamp(0, 100),
                                                    width: 18,
                                                    color:
                                                        percent >= 75
                                                            ? Colors.green
                                                            : Colors.redAccent,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          6,
                                                        ),
                                                  ),
                                                ],
                                              );
                                            },
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                            const SizedBox(height: 20),

                            // === OVERALL AVERAGE ===
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.green.shade50,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    "Overall Average",
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  Text(
                                    "${overallAverage.toStringAsFixed(1)}%",
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color:
                                          overallAverage >= 75
                                              ? Colors.green
                                              : Colors.redAccent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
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
