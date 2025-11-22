import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kis_performance_tracker/components/components_barrel.dart';

class SectionSchedule extends StatefulWidget {
  final String sectionId;
  final String subjectId;

  const SectionSchedule({
    super.key,
    required this.sectionId,
    required this.subjectId,
  });

  @override
  State<SectionSchedule> createState() => _SectionScheduleState();
}

class _SectionScheduleState extends State<SectionSchedule> {
  bool isLoading = true;
  late String employeeId;
  late String subject;
  late String subjectId;
  Map<String, List<Map<String, dynamic>>> weeklySchedule = {};

  @override
  void initState() {
    super.initState();
    _loadSharedPrefsAndFetch();
  }

  Future<void> _loadSharedPrefsAndFetch() async {
    final prefs = await SharedPreferences.getInstance();
    employeeId = prefs.getString('employeeId') ?? '';
    subject = prefs.getString('subject') ?? '';
    subjectId = prefs.getString('subjectId') ?? '';

    if (employeeId.isEmpty || subjectId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Missing teacher credentials.")),
      );
      return;
    }

    await _fetchSchedule();
  }

  Future<void> _fetchSchedule() async {
    try {
      final doc =
          await FirebaseFirestore.instance
              .collection('Sections')
              .doc(widget.sectionId)
              .get();

      final data = doc.data();
      if (data == null || !data.containsKey('weeklySchedule')) {
        weeklySchedule = {};
      } else {
        final ws = Map<String, dynamic>.from(data['weeklySchedule']);
        weeklySchedule = ws.map((day, slots) {
          final List<Map<String, dynamic>> list =
              List<Map<String, dynamic>>.from(slots);
          // Filter only this teacher’s subject
          final filtered =
              list.where((e) => e['subjectId'] == subjectId).toList();
          return MapEntry(day, filtered);
        });
      }
    } catch (e) {
      debugPrint("⚠️ Error fetching schedule: $e");
    }

    if (mounted) setState(() => isLoading = false);
  }

  Future<void> _addSchedule() async {
    final daysOfWeek = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday'];
    String? selectedDay;
    TimeOfDay? startTime;
    TimeOfDay? endTime;

    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text("Add Schedule"),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: selectedDay,
                    hint: const Text("Select Day"),
                    onChanged: (v) => setDialogState(() => selectedDay = v),
                    items:
                        daysOfWeek
                            .map(
                              (d) => DropdownMenuItem(value: d, child: Text(d)),
                            )
                            .toList(),
                  ),
                  const SizedBox(height: 10),
                  _buildTimePickerTile(
                    label: "Start Time",
                    time: startTime,
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay.now(),
                      );
                      if (picked != null) {
                        setDialogState(() => startTime = picked);
                      }
                    },
                  ),
                  _buildTimePickerTile(
                    label: "End Time",
                    time: endTime,
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay.now(),
                      );
                      if (picked != null) {
                        setDialogState(() => endTime = picked);
                      }
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text("Cancel"),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (selectedDay == null ||
                        startTime == null ||
                        endTime == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text("Complete all fields.")),
                      );
                      return;
                    }

                    final sTime = startTime!.format(context);
                    final eTime = endTime!.format(context);

                    await _writeSchedule(selectedDay!, sTime, eTime);
                    if (context.mounted) Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.indigo,
                  ),
                  child: const Text("Add"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _writeSchedule(String day, String start, String end) async {
    try {
      final firestore = FirebaseFirestore.instance;
      final teacherRef = firestore.collection('Teachers').doc(employeeId);
      final sectionRef = firestore.collection('Sections').doc(widget.sectionId);

      final scheduleEntry = {
        'subjectId': subjectId,
        'startTime': start,
        'endTime': end,
      };

      // Update Section copy
      await firestore.runTransaction((tx) async {
        final secSnap = await tx.get(sectionRef);
        final sectionData = secSnap.data() ?? {};
        final ws = Map<String, dynamic>.from(
          sectionData['weeklySchedule'] ?? {},
        );
        final List<Map<String, dynamic>> dayList =
            ws[day] != null ? List<Map<String, dynamic>>.from(ws[day]) : [];

        dayList.add({
          'subject': subject,
          'subjectId': subjectId,
          'teacherId': employeeId,
          'startTime': start,
          'endTime': end,
        });

        ws[day] = dayList;
        tx.update(sectionRef, {'weeklySchedule': ws});
      });

      // Update Teacher copy
      await teacherRef.set({
        'weeklySchedule': {
          widget.sectionId: {
            day: FieldValue.arrayUnion([scheduleEntry]),
          },
        },
      }, SetOptions(merge: true));

      await _fetchSchedule();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Schedule added successfully.")),
      );
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Failed to add: $e")));
    }
  }

  Future<void> _deleteSchedule(String day, Map<String, dynamic> entry) async {
    try {
      final firestore = FirebaseFirestore.instance;
      final teacherRef = firestore.collection('Teachers').doc(employeeId);
      final sectionRef = firestore.collection('Sections').doc(widget.sectionId);

      // Remove from Section
      await firestore.runTransaction((tx) async {
        final secSnap = await tx.get(sectionRef);
        final data = secSnap.data() ?? {};
        final ws = Map<String, dynamic>.from(data['weeklySchedule'] ?? {});
        final List<Map<String, dynamic>> dayList =
            ws[day] != null ? List<Map<String, dynamic>>.from(ws[day]) : [];

        dayList.removeWhere(
          (e) =>
              e['subjectId'] == entry['subjectId'] &&
              e['startTime'] == entry['startTime'] &&
              e['endTime'] == entry['endTime'],
        );

        ws[day] = dayList;
        tx.update(sectionRef, {'weeklySchedule': ws});
      });

      // Remove from Teacher
      await teacherRef.update({
        'weeklySchedule.${widget.sectionId}.$day': FieldValue.arrayRemove([
          {
            'subjectId': entry['subjectId'],
            'startTime': entry['startTime'],
            'endTime': entry['endTime'],
          },
        ]),
      });

      await _fetchSchedule();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Schedule deleted.")));
    } catch (e) {
      debugPrint("❌ Delete failed: $e");
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Failed to delete: $e")));
    }
  }

  Widget _buildTimePickerTile({
    required String label,
    required TimeOfDay? time,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      title: Text(label),
      trailing: Text(
        time != null ? time.format(context) : "Select",
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return teacher_custom_scaffold(
      title: "${widget.sectionId} Schedule",
      bodyContent:
          isLoading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                children: [
                  const SizedBox(height: 12),

                  /// --- Schedule Display ---
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.all(16),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 5,
                            offset: const Offset(2, 3),
                          ),
                        ],
                      ),
                      child: Builder(
                        builder: (context) {
                          if (weeklySchedule.isEmpty) {
                            return const Center(
                              child: Text(
                                "No schedule found for this section.",
                                style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.black54,
                                ),
                              ),
                            );
                          }

                          // ✅ Always show Monday → Friday order
                          final orderedDays = [
                            'Monday',
                            'Tuesday',
                            'Wednesday',
                            'Thursday',
                            'Friday',
                          ];
                          final orderedEntries =
                              weeklySchedule.entries.toList()..sort(
                                (a, b) => orderedDays
                                    .indexOf(a.key)
                                    .compareTo(orderedDays.indexOf(b.key)),
                              );

                          return ListView(
                            physics: const BouncingScrollPhysics(),
                            children:
                                orderedEntries.map((entry) {
                                  final day = entry.key;
                                  final schedules = entry.value;

                                  if (schedules.isEmpty) {
                                    return const SizedBox.shrink();
                                  }

                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      /// --- Day Header ---
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 6,
                                        ),
                                        child: Text(
                                          day,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 18,
                                            color: Colors.indigo,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),

                                      /// --- Schedule Cards ---
                                      ...schedules.map(
                                        (sched) => Card(
                                          margin: const EdgeInsets.symmetric(
                                            vertical: 4,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          elevation: 2,
                                          child: ListTile(
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                  horizontal: 16,
                                                  vertical: 6,
                                                ),
                                            title: Text(
                                              "${sched['startTime']} - ${sched['endTime']}",
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w500,
                                                fontSize: 15,
                                              ),
                                            ),
                                            trailing: IconButton(
                                              icon: const Icon(
                                                Icons.delete,
                                                color: Colors.redAccent,
                                              ),
                                              tooltip: "Delete schedule",
                                              onPressed:
                                                  () => _deleteSchedule(
                                                    day,
                                                    sched,
                                                  ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const Divider(thickness: 1),
                                    ],
                                  );
                                }).toList(),
                          );
                        },
                      ),
                    ),
                  ),

                  /// --- Add Schedule Button ---
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: ElevatedButton.icon(
                      onPressed: _addSchedule,
                      icon: const Icon(Icons.add),
                      label: const Text("Add Schedule"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.indigo,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          vertical: 14,
                          horizontal: 40,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                        elevation: 4,
                      ),
                    ),
                  ),
                ],
              ),
    );
  }
}
