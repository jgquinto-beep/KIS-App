import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kis_performance_tracker/components/components_barrel.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  int currentMonthIndex = DateTime.now().month - 1;
  final year = DateTime.now().year;
  bool isMonthlyGraph = true;

  Map<String, dynamic>? monthData;
  bool isLoading = true;
  String? lrn;
  String? section;

  @override
  void initState() {
    super.initState();
    _loadStudentInfo();
  }

  Future<void> _loadStudentInfo() async {
    final prefs = await SharedPreferences.getInstance();
    lrn = prefs.getString('lrn');
    section = prefs.getString('section');
    if (lrn == null || section == null) {
      debugPrint("Missing LRN or section in SharedPrefs");
      return;
    }
    _fetchAttendanceData();
  }

  Future<void> _fetchAttendanceData() async {
    setState(() => isLoading = true);

    final monthId =
        "$year-${(currentMonthIndex + 1).toString().padLeft(2, '0')}";
    final docRef = FirebaseFirestore.instance
        .collection("Sections")
        .doc(section)
        .collection("StudentPersonalAttendance")
        .doc(lrn)
        .collection("attendance")
        .doc(monthId);

    final snapshot = await docRef.get();

    if (snapshot.exists) {
      setState(() {
        monthData = snapshot.data();
        isLoading = false;
      });
    } else {
      setState(() {
        monthData = null;
        isLoading = false;
      });
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case "Present":
        return Colors.green;
      case "Absent":
        return Colors.red;
      case "Late":
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  Widget _summaryChip(String label, int count, Color color) {
    return Chip(
      label: Text("$label: $count"),
      backgroundColor: color.withOpacity(0.15),
      labelStyle: TextStyle(color: color, fontWeight: FontWeight.bold),
      elevation: 0.5,
    );
  }

  String formatDay(int day, int month, int year) {
    final date = DateTime(year, month, day);
    return DateFormat('EEEE, MMM d').format(date);
  }

  // Updated method: Building the Bar Chart
  Widget _buildGraph(int p, int a, int l) {
    final maxValue = [p, a, l].reduce((x, y) => x > y ? x : y).toDouble();
    final data = [
      {"label": "Present", "count": p, "color": Colors.green},
      {"label": "Absent", "count": a, "color": Colors.red},
      {"label": "Late", "count": l, "color": Colors.orange},
    ];

    return SizedBox(
      height: 220,
      child: BarChart(
        BarChartData(
          maxY: maxValue + 1,
          barGroups: List.generate(data.length, (i) {
            final entry = data[i];
            return BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: (entry["count"] as int).toDouble(),
                  color: entry["color"] as Color,
                  width: 28,
                  borderRadius: BorderRadius.circular(6),
                ),
              ],
            );
          }),
          titlesData: FlTitlesData(
            leftTitles: AxisTitles(
              sideTitles: SideTitles(showTitles: true, reservedSize: 30),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget:
                    (val, _) => Padding(
                      padding: const EdgeInsets.only(top: 6.0),
                      child: Text(
                        val.toInt() < data.length
                            ? data[val.toInt()]["label"] as String
                            : "",
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
              ),
            ),
            rightTitles: const AxisTitles(),
            topTitles: const AxisTitles(),
          ),
          gridData: FlGridData(show: true, drawVerticalLine: false),
          borderData: FlBorderData(show: false),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final monthName = DateFormat.MMMM().format(
      DateTime(year, currentMonthIndex + 1),
    );

    final monthlyPresent = monthData?["MonthlyPresent"] ?? 0;
    final monthlyAbsent = monthData?["MonthlyAbsent"] ?? 0;
    final monthlyLate = monthData?["MonthlyLate"] ?? 0;

    final days =
        monthData?.keys
            .where((k) => int.tryParse(k) != null)
            .map((k) => int.parse(k))
            .toList() ??
        [];
    days.sort();

    return student_custom_scaffold(
      title: "My Attendance",
      bodyContent: SizedBox.expand(
        child:
            isLoading
                ? const Center(child: CircularProgressIndicator())
                : Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.88),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  margin: const EdgeInsets.all(10),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      children: [
                        // Monthly Summary
                        Card(
                          color: Colors.white,
                          elevation: 4,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    const Expanded(
                                      child: Text(
                                        "This Month's Attendance",
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        InkWell(
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                          splashColor: Colors.transparent,
                                          highlightColor: Colors.transparent,
                                          hoverColor: Colors.transparent,
                                          onTap: () {
                                            setState(() {
                                              currentMonthIndex =
                                                  (currentMonthIndex - 1 + 12) %
                                                  12;
                                            });
                                            _fetchAttendanceData();
                                          },
                                          child: const Padding(
                                            padding: EdgeInsets.all(8.0),
                                            child: Icon(Icons.arrow_left),
                                          ),
                                        ),
                                        Text(
                                          monthName.toUpperCase(),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        InkWell(
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                          splashColor: Colors.transparent,
                                          highlightColor: Colors.transparent,
                                          hoverColor: Colors.transparent,
                                          onTap: () {
                                            setState(() {
                                              currentMonthIndex =
                                                  (currentMonthIndex + 1) % 12;
                                            });
                                            _fetchAttendanceData();
                                          },
                                          child: const Padding(
                                            padding: EdgeInsets.all(8.0),
                                            child: Icon(Icons.arrow_right),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  spacing: 10,
                                  runSpacing: 8,
                                  children: [
                                    _summaryChip(
                                      "Present",
                                      monthlyPresent,
                                      Colors.green,
                                    ),
                                    _summaryChip(
                                      "Absent",
                                      monthlyAbsent,
                                      Colors.red,
                                    ),
                                    _summaryChip(
                                      "Late",
                                      monthlyLate,
                                      Colors.orange,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 20),

                        // Daily Attendance Cards
                        if (days.isEmpty)
                          const Center(
                            child: Text("No attendance records available."),
                          )
                        else
                          SizedBox(
                            height: 400,
                            child: PageView.builder(
                              controller: PageController(
                                viewportFraction: 0.92,
                              ),
                              itemCount: days.length,
                              itemBuilder: (context, index) {
                                final day = days[index];
                                final subjects = Map<String, dynamic>.from(
                                  monthData![day.toString()] ?? {},
                                );

                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  child: Card(
                                    color: Colors.white,
                                    elevation: 5,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: SingleChildScrollView(
                                        child: Column(
                                          children: [
                                            Text(
                                              formatDay(
                                                day,
                                                currentMonthIndex + 1,
                                                year,
                                              ),
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 18,
                                              ),
                                            ),
                                            const Divider(),
                                            Container(
                                              decoration: BoxDecoration(
                                                color: Colors.blue.shade50,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    vertical: 8,
                                                    horizontal: 12,
                                                  ),
                                              child: const Row(
                                                children: [
                                                  Expanded(
                                                    flex: 2,
                                                    child: Text(
                                                      "Subject",
                                                      style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                  ),
                                                  Expanded(
                                                    flex: 1,
                                                    child: Align(
                                                      alignment:
                                                          Alignment.centerRight,
                                                      child: Text(
                                                        "Status",
                                                        style: TextStyle(
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            ...subjects.entries.map((entry) {
                                              final subject =
                                                  entry.key.split("_").first;
                                              final status = entry.value;
                                              return Container(
                                                color:
                                                    subjects.keys
                                                            .toList()
                                                            .indexOf(entry.key)
                                                            .isEven
                                                        ? Colors.white
                                                        : Colors.grey.shade50,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      vertical: 10,
                                                      horizontal: 12,
                                                    ),
                                                child: Row(
                                                  children: [
                                                    Expanded(
                                                      flex: 2,
                                                      child: Text(subject),
                                                    ),
                                                    Expanded(
                                                      flex: 1,
                                                      child: Align(
                                                        alignment:
                                                            Alignment
                                                                .centerRight,
                                                        child: Chip(
                                                          label: Text(status),
                                                          backgroundColor:
                                                              _statusColor(
                                                                status,
                                                              ).withOpacity(
                                                                0.15,
                                                              ),
                                                          labelStyle: TextStyle(
                                                            color: _statusColor(
                                                              status,
                                                            ),
                                                            fontWeight:
                                                                FontWeight.bold,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              );
                                            }),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),

                        const SizedBox(height: 16),
                        const Text(
                          "⬅️ Swipe to view other days ➡️",
                          style: TextStyle(color: Colors.grey),
                        ),
                        const SizedBox(height: 20),

                        // Bar Graph Section
                        Card(
                          color: Colors.white,
                          elevation: 4,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Text("View Graph:"),
                                    const SizedBox(width: 10),
                                    ChoiceChip(
                                      label: const Text("5 Days"),
                                      selected: !isMonthlyGraph,
                                      onSelected:
                                          (_) => setState(
                                            () => isMonthlyGraph = false,
                                          ),
                                    ),
                                    const SizedBox(width: 10),
                                    ChoiceChip(
                                      label: const Text("Monthly"),
                                      selected: isMonthlyGraph,
                                      onSelected:
                                          (_) => setState(
                                            () => isMonthlyGraph = true,
                                          ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                _buildGraph(
                                  monthlyPresent,
                                  monthlyAbsent,
                                  monthlyLate,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
      ),
    );
  }
}
