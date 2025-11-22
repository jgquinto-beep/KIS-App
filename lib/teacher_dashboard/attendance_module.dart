import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:kis_performance_tracker/components/components_barrel.dart';

class AttendanceModule extends StatefulWidget {
  final String sectionId;
  final String subjectId;
  const AttendanceModule({
    super.key,
    required this.sectionId,
    required this.subjectId,
  });

  @override
  State<AttendanceModule> createState() => _AttendanceModuleState();
}

class _AttendanceModuleState extends State<AttendanceModule> {
  List<Map<String, dynamic>> students = [];
  DateTime selectedDate = DateTime.now();
  bool hasRecord = false;
  bool isLoading = true;
  bool _sortAscending = true;
  Map<String, dynamic> attendanceData = {};

  final firestore = FirebaseFirestore.instance;

  String get formattedDate =>
      "${selectedDate.year}-${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.day.toString().padLeft(2, '0')}";

  String get monthId =>
      "${selectedDate.year}-${selectedDate.month.toString().padLeft(2, '0')}";

  final Color presentColor = Colors.green;
  final Color absentColor = Colors.red;
  final Color lateColor = Colors.orange;

  @override
  void initState() {
    super.initState();
    _loadStudentsAndCheckAttendance();
  }

  Future<void> _loadStudentsAndCheckAttendance() async {
    try {
      final sectionDoc =
          await firestore.collection('Sections').doc(widget.sectionId).get();

      final studentList = List<Map<String, dynamic>>.from(
        sectionDoc.data()?['students'] ?? [],
      );

      setState(() {
        students = studentList;
      });

      await _checkExistingAttendance();
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Error loading students: $e")));
    }
  }

  Future<void> _checkExistingAttendance() async {
    try {
      final docRef = firestore
          .collection('Sections')
          .doc(widget.sectionId)
          .collection('subjects')
          .doc(widget.subjectId)
          .collection('AttendanceRecords')
          .doc(monthId);

      final snapshot = await docRef.get();

      if (snapshot.exists) {
        final data = snapshot.data()!;
        final dayData = data["${selectedDate.day}"];
        if (dayData != null) {
          setState(() {
            attendanceData = Map<String, dynamic>.from(dayData);
            hasRecord = true;
          });
        } else {
          setState(() {
            hasRecord = false;
          });
        }
      } else {
        setState(() {
          hasRecord = false;
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Error checking attendance: $e")));
    } finally {
      setState(() => isLoading = false);
    }
  }

  Future<void> _pickDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null && picked != selectedDate) {
      setState(() {
        selectedDate = picked;
        isLoading = true;
      });
      await _checkExistingAttendance();
    }
  }

  // 🟩 RECORDING POPUP FLOW
  void _startRecordingFlow() {
    int currentIndex = 0;
    Map<String, String> temp = {};

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final current = students[currentIndex];
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Text("Record Attendance - $formattedDate"),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    current['name'],
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children:
                        ["Present", "Absent", "Late"].map((status) {
                          final isSelected = temp[current['lrn']] == status;
                          final Color bg =
                              status == "Present"
                                  ? presentColor
                                  : status == "Absent"
                                  ? absentColor
                                  : lateColor;
                          return ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor:
                                  isSelected ? bg : Colors.grey.shade200,
                              foregroundColor:
                                  isSelected ? Colors.white : Colors.black,
                            ),
                            onPressed: () {
                              setDialogState(() {
                                temp[current['lrn']] = status;
                              });
                            },
                            child: Text(status),
                          );
                        }).toList(),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text("Attendance recording cancelled."),
                      ),
                    );
                  },
                  child: const Text("Cancel"),
                ),
                if (currentIndex > 0)
                  TextButton(
                    onPressed: () {
                      setDialogState(() => currentIndex--);
                    },
                    child: const Text("Prev"),
                  ),
                if (currentIndex < students.length - 1)
                  ElevatedButton(
                    onPressed: () {
                      setDialogState(() => currentIndex++);
                    },
                    child: const Text("Next"),
                  )
                else
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () async {
                      final confirmed = await _confirmFinalize(context);
                      if (confirmed) {
                        Navigator.pop(context);
                        _saveAttendance(temp);
                      }
                    },
                    child: const Text("Finish"),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  Future<bool> _confirmFinalize(BuildContext context) async {
    return await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder:
              (_) => AlertDialog(
                title: const Text("Finalize Attendance"),
                content: const Text(
                  "Are you sure you want to save this attendance record?",
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text("Cancel"),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text("Confirm"),
                  ),
                ],
              ),
        ) ??
        false;
  }

  // 🟨 CHANGE INDIVIDUAL STATUS DIRECTLY
  Future<void> _changeStudentStatus(
    BuildContext context,
    String lrn,
    String name,
  ) async {
    final currentStatus = attendanceData[lrn]?['status'] ?? 'Absent';
    String? newStatus = await showDialog<String>(
      context: context,
      builder:
          (context) => SimpleDialog(
            title: Text('Change status for $name'),
            children: [
              for (var status in ['Present', 'Absent', 'Late'])
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, status),
                  child: Row(
                    children: [
                      Icon(
                        status == 'Present'
                            ? Icons.check_circle
                            : status == 'Absent'
                            ? Icons.cancel
                            : Icons.access_time,
                        color:
                            status == 'Present'
                                ? Colors.green
                                : status == 'Late'
                                ? Colors.orange
                                : Colors.red,
                      ),
                      const SizedBox(width: 10),
                      Text(status),
                    ],
                  ),
                ),
            ],
          ),
    );

    if (newStatus == null || newStatus == currentStatus) return;

    final confirmed =
        await showDialog<bool>(
          context: context,
          builder:
              (context) => AlertDialog(
                title: const Text('Confirm Change'),
                content: Text(
                  'Change $name\'s status from $currentStatus to $newStatus?',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Confirm'),
                  ),
                ],
              ),
        ) ??
        false;

    if (!confirmed) return;

    // update locally
    setState(() {
      attendanceData[lrn]?['status'] = newStatus;
    });

    // update Firestore
    try {
      final docRef = firestore
          .collection('Sections')
          .doc(widget.sectionId)
          .collection('subjects')
          .doc(widget.subjectId)
          .collection('AttendanceRecords')
          .doc(monthId);

      await docRef.update({'${selectedDate.day}.$lrn.status': newStatus});

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("$name's status updated to $newStatus")),
      );
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Failed to update: $e")));
    }
  }

  // 🟩 SAVE ATTENDANCE
  Future<void> _saveAttendance(Map<String, String> temp) async {
    try {
      final batch = firestore.batch();

      final teacherDoc = firestore
          .collection('Sections')
          .doc(widget.sectionId)
          .collection('subjects')
          .doc(widget.subjectId)
          .collection('AttendanceRecords')
          .doc(monthId);

      final monthSnapshot = await teacherDoc.get();
      Map<String, dynamic> monthData = monthSnapshot.data() ?? {};

      monthData["${selectedDate.day}"] = {
        for (var s in students)
          s['lrn']: {"name": s['name'], "status": temp[s['lrn']] ?? "Absent"},
      };

      int totalPresent = 0;
      int totalAbsent = 0;
      int totalLate = 0;

      monthData.forEach((key, value) {
        if (int.tryParse(key) != null && value is Map<String, dynamic>) {
          value.forEach((lrn, info) {
            final status = info["status"];
            if (status == "Present") totalPresent++;
            if (status == "Absent") totalAbsent++;
            if (status == "Late") totalLate++;
          });
        }
      });

      monthData['MonthlyPresent'] = totalPresent;
      monthData['MonthlyAbsent'] = totalAbsent;
      monthData['MonthlyLate'] = totalLate;

      batch.set(teacherDoc, monthData, SetOptions(merge: false));

      for (final entry in temp.entries) {
        final studentLrn = entry.key;
        final status = entry.value;

        final studentDoc = firestore
            .collection('Sections')
            .doc(widget.sectionId)
            .collection('StudentPersonalAttendance')
            .doc(studentLrn)
            .collection('attendance')
            .doc(monthId);

        final studentSnapshot = await studentDoc.get();
        Map<String, dynamic> studentMonth = studentSnapshot.data() ?? {};

        studentMonth["${selectedDate.day}"] ??= {};
        studentMonth["${selectedDate.day}"][widget.subjectId] = status;

        int sPresent = 0, sAbsent = 0, sLate = 0;
        studentMonth.forEach((day, subjects) {
          if (int.tryParse(day) != null && subjects is Map) {
            subjects.forEach((subjectId, stat) {
              if (stat == "Present") sPresent++;
              if (stat == "Absent") sAbsent++;
              if (stat == "Late") sLate++;
            });
          }
        });

        studentMonth['MonthlyPresent'] = sPresent;
        studentMonth['MonthlyAbsent'] = sAbsent;
        studentMonth['MonthlyLate'] = sLate;

        batch.set(studentDoc, studentMonth, SetOptions(merge: false));
      }

      await batch.commit();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Attendance for $formattedDate saved.")),
      );

      setState(() {
        selectedDate = selectedDate.add(const Duration(days: 1));
        isLoading = true;
        hasRecord = false;
      });

      await _checkExistingAttendance();
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Error saving: $e")));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final sortedStudents = [...students];
    sortedStudents.sort((a, b) {
      final nameA = a['name'].toString().toLowerCase();
      final nameB = b['name'].toString().toLowerCase();
      return _sortAscending ? nameA.compareTo(nameB) : nameB.compareTo(nameA);
    });

    return teacher_custom_scaffold(
      title: 'Attendance',
      bodyContent: SafeArea(
        child: Column(
          children: [
            // 🔹 DATE PICKER
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: InkWell(
                onTap: () => _pickDate(context),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "Date: $formattedDate",
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Icon(
                        Icons.calendar_today,
                        size: 16,
                        color: Colors.white,
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 10),

            // 🔹 WHEN THERE'S NO RECORD YET
            if (!hasRecord)
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        "No attendance record for $formattedDate",
                        style: const TextStyle(
                          color: Color.fromARGB(255, 197, 13, 0),
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.play_arrow),
                        label: const Text("Record Attendance"),
                        onPressed: _startRecordingFlow,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 🔹 HEADER BAR
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.indigo.shade500,
                            Colors.indigo.shade700,
                          ],
                        ),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(12),
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 16,
                      ),
                      child: const Text(
                        "ATTENDANCE RECORD",
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),

                    // 🔹 MATERIAL DATA TABLE
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.vertical,
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: const BorderRadius.vertical(
                              bottom: Radius.circular(12),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.grey.withOpacity(0.15),
                                spreadRadius: 1,
                                blurRadius: 3,
                                offset: const Offset(0, 1),
                              ),
                            ],
                          ),
                          child: DataTable(
                            sortColumnIndex: 0,
                            sortAscending: _sortAscending,
                            headingRowColor: WidgetStateProperty.all(
                              Colors.indigo.shade50,
                            ),
                            dataRowColor:
                                WidgetStateProperty.resolveWith<Color?>((
                                  Set<WidgetState> states,
                                ) {
                                  if (states.contains(WidgetState.hovered)) {
                                    return Colors.blue.shade50;
                                  }
                                  return null;
                                }),
                            columns: [
                              DataColumn(
                                label: Row(
                                  children: [
                                    const Text(
                                      'Student Name',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                    Icon(
                                      _sortAscending
                                          ? Icons.arrow_downward
                                          : Icons.arrow_upward,
                                      size: 16,
                                      color: Colors.grey.shade600,
                                    ),
                                  ],
                                ),
                                onSort: (columnIndex, ascending) {
                                  setState(() {
                                    _sortAscending = ascending;
                                  });
                                },
                              ),
                              const DataColumn(
                                label: Text(
                                  'Status',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ],
                            rows:
                                sortedStudents.map((s) {
                                  final lrn = s['lrn'];
                                  final status =
                                      attendanceData[lrn]?['status'] ??
                                      "Absent";
                                  final color =
                                      status == "Present"
                                          ? presentColor
                                          : status == "Late"
                                          ? lateColor
                                          : absentColor;

                                  return DataRow(
                                    cells: [
                                      DataCell(
                                        Text(
                                          s['name'],
                                          style: const TextStyle(fontSize: 14),
                                        ),
                                      ),
                                      DataCell(
                                        Align(
                                          alignment: Alignment.centerLeft,
                                          child: _statusBadge(
                                            status,
                                            color,
                                            () => _changeStudentStatus(
                                              context,
                                              s['lrn'],
                                              s['name'],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                }).toList(),
                          ),
                        ),
                      ),
                    ),

                    // 🔹 FOOTER SUMMARY
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Chip(
                            avatar: const Icon(
                              Icons.check_circle,
                              color: Colors.green,
                            ),
                            label: Text(
                              "Present: ${attendanceData.values.where((v) => v['status'] == 'Present').length}",
                            ),
                            backgroundColor: Colors.green.shade50,
                          ),
                          Chip(
                            avatar: const Icon(Icons.cancel, color: Colors.red),
                            label: Text(
                              "Absent: ${attendanceData.values.where((v) => v['status'] == 'Absent').length}",
                            ),
                            backgroundColor: Colors.red.shade50,
                          ),
                          Chip(
                            avatar: const Icon(
                              Icons.access_time,
                              color: Colors.orange,
                            ),
                            label: Text(
                              "Late: ${attendanceData.values.where((v) => v['status'] == 'Late').length}",
                            ),
                            backgroundColor: Colors.orange.shade50,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _statusBadge(String status, Color color, VoidCallback onTap) {
    IconData icon;
    switch (status) {
      case "Present":
        icon = Icons.check_circle;
        break;
      case "Late":
        icon = Icons.access_time;
        break;
      default:
        icon = Icons.cancel;
    }

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.15),
          border: Border.all(color: color, width: 1.5),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 6),
            Text(
              status,
              style: TextStyle(color: color, fontWeight: FontWeight.bold),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.edit, color: Colors.grey, size: 16),
          ],
        ),
      ),
    );
  }
}
