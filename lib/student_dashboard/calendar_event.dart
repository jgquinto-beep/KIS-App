import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:intl/intl.dart';
import 'package:kis_performance_tracker/components/components_barrel.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay = DateTime.now();
  final DateFormat _timeFormat = DateFormat.jm();

  /// Get the student's document ID (LRN) for the currently authenticated user.
  Future<String?> _getStudentLrn() async {
    final prefs = await SharedPreferences.getInstance();
    final String? lrn = prefs.getString(
      'lrn',
    ); // Lookup LRN from SharedPreferences
    if (lrn != null) return lrn;

    // If LRN is not in SharedPreferences, retrieve it from Firestore using the current user UID
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    final query =
        await FirebaseFirestore.instance
            .collection('Students')
            .where('uid', isEqualTo: user.uid)
            .limit(1)
            .get();

    if (query.docs.isEmpty) return null;
    return query.docs.first.id; // Return the document ID as LRN
  }

  CollectionReference<Map<String, dynamic>> _eventsRefFor(String lrn) {
    return FirebaseFirestore.instance
        .collection('Students')
        .doc(lrn)
        .collection('CalendarEvents');
  }

  Stream<List<Map<String, dynamic>>> _eventsForDayStream(
    String lrn,
    DateTime day,
  ) {
    final start = DateTime(day.year, day.month, day.day);
    final end = start.add(const Duration(days: 1));

    final query = _eventsRefFor(lrn)
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where('date', isLessThan: Timestamp.fromDate(end))
        .orderBy('date');

    return query.snapshots().map(
      (snap) =>
          snap.docs.map((d) {
            final map = Map<String, dynamic>.from(d.data());
            map['id'] = d.id;
            return map;
          }).toList(),
    );
  }

  Future<TimeOfDay?> _showTimeSpinner(
    BuildContext ctx,
    TimeOfDay initial,
  ) async {
    final res = await showModalBottomSheet<TimeOfDay>(
      context: ctx,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.0)),
      ),
      backgroundColor: Colors.white,
      builder: (context) {
        DateTime initialDt = DateTime(2000, 1, 1, initial.hour, initial.minute);
        DateTime current = initialDt;

        return SizedBox(
          height: 320,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 8,
                ),
                decoration: const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: Colors.black12, width: 0.5),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed:
                          () => Navigator.of(context).pop<TimeOfDay?>(null),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                    const Text(
                      'Select Time',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        final selectedTime = TimeOfDay(
                          hour: current.hour,
                          minute: current.minute,
                        );
                        Navigator.of(context).pop<TimeOfDay?>(selectedTime);
                      },
                      child: const Text('Done'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: CupertinoDatePicker(
                  mode: CupertinoDatePickerMode.time,
                  initialDateTime: initialDt,
                  use24hFormat: false,
                  backgroundColor: Colors.transparent,
                  onDateTimeChanged: (dt) {
                    current = dt;
                  },
                ),
              ),
            ],
          ),
        );
      },
    );

    return res;
  }

  void _addEventDialog(String lrn) {
    final titleController = TextEditingController();
    final placeController = TextEditingController();
    final descriptionController = TextEditingController();
    TimeOfDay? selectedTime;

    final eventDate = _selectedDay ?? DateTime.now();
    final dateLabel = DateFormat.yMMMd().format(eventDate);

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Text('Add Event for $dateLabel'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleController,
                      decoration: InputDecoration(
                        labelText: 'Title',
                        filled: true,
                        fillColor: Colors.grey[100],
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.grey[100],
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              selectedTime == null
                                  ? 'No time selected'
                                  : 'Time: ${selectedTime!.format(context)}',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                          ),
                          onPressed: () async {
                            final picked = await _showTimeSpinner(
                              context,
                              TimeOfDay.now(),
                            );
                            if (picked != null) {
                              setState(() => selectedTime = picked);
                            }
                          },
                          child: const Icon(
                            Icons.access_time,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: placeController,
                      decoration: InputDecoration(
                        labelText: 'Place',
                        filled: true,
                        fillColor: Colors.grey[100],
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: descriptionController,
                      decoration: InputDecoration(
                        labelText: 'Description',
                        filled: true,
                        fillColor: Colors.grey[100],
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      minLines: 1,
                      maxLines: 3,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final hour = selectedTime?.hour ?? 0;
                    final minute = selectedTime?.minute ?? 0;
                    final eventDateTime = DateTime(
                      eventDate.year,
                      eventDate.month,
                      eventDate.day,
                      hour,
                      minute,
                    );

                    await _eventsRefFor(lrn).add({
                      'title': titleController.text.trim(),
                      'place': placeController.text.trim(),
                      'description': descriptionController.text.trim(),
                      'date': Timestamp.fromDate(eventDateTime),
                      'timeString': _timeFormat.format(eventDateTime),
                      'createdAt': FieldValue.serverTimestamp(),
                      'type': 'personal',
                      'uid': FirebaseAuth.instance.currentUser?.uid,
                    });

                    if (context.mounted) Navigator.pop(ctx);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                  ),
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return student_custom_scaffold(
      title: 'Calendar',
      bodyContent: FutureBuilder<String?>(
        future: _getStudentLrn(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snap.hasData || snap.data == null) {
            return const Center(child: Text('Student record not found.'));
          }
          final lrn = snap.data!;
          final selectedDay = _selectedDay ?? _focusedDay;

          return Stack(
            children: [
              Column(
                children: [
                  Container(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.06),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: TableCalendar(
                      firstDay: DateTime.utc(2020, 1, 1),
                      lastDay: DateTime.utc(2030, 12, 31),
                      focusedDay: _focusedDay,
                      selectedDayPredicate:
                          (day) => isSameDay(_selectedDay, day),
                      onDaySelected: (selected, focused) {
                        setState(() {
                          _selectedDay = selected;
                          _focusedDay = focused;
                        });
                      },
                      headerStyle: HeaderStyle(
                        titleTextStyle: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                        formatButtonVisible: false,
                        titleCentered: true,
                      ),
                      calendarStyle: const CalendarStyle(
                        todayDecoration: BoxDecoration(
                          color: Colors.blue,
                          shape: BoxShape.circle,
                        ),
                        selectedDecoration: BoxDecoration(
                          color: Colors.green,
                          shape: BoxShape.circle,
                        ),
                        outsideDaysVisible: false,
                      ),
                    ),
                  ),
                  Expanded(
                    child: StreamBuilder<List<Map<String, dynamic>>>(
                      stream: _eventsForDayStream(lrn, selectedDay),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        final events = snapshot.data ?? [];
                        if (events.isEmpty) {
                          return const Center(
                            child: Text('No events for this day.'),
                          );
                        }
                        return ListView.separated(
                          itemCount: events.length,
                          separatorBuilder:
                              (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, i) {
                            final e = events[i];
                            final Timestamp? ts = e['date'] as Timestamp?;
                            final dt = ts?.toDate();
                            final timeDisplay =
                                e['timeString'] ??
                                (dt != null ? _timeFormat.format(dt) : '');
                            final dateDisplay =
                                dt != null ? DateFormat.yMMMd().format(dt) : '';
                            return Card(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              elevation: 2,
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                leading: CircleAvatar(
                                  backgroundColor: Colors.green.withOpacity(
                                    0.12,
                                  ),
                                  child: const Icon(
                                    Icons.event,
                                    color: Colors.green,
                                  ),
                                ),
                                title: Text(
                                  e['title'] ?? '',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (timeDisplay.isNotEmpty)
                                      Text('⏰ $timeDisplay'),
                                    if ((e['place'] ?? '')
                                        .toString()
                                        .isNotEmpty)
                                      Text('📍 ${e['place']}'),
                                    if ((e['description'] ?? '')
                                        .toString()
                                        .isNotEmpty)
                                      Text('📝 ${e['description']}'),
                                    if (dateDisplay.isNotEmpty)
                                      Text(
                                        dateDisplay,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey,
                                        ),
                                      ),
                                  ],
                                ),
                                trailing: IconButton(
                                  icon: const Icon(
                                    Icons.delete,
                                    color: Colors.red,
                                  ),
                                  onPressed: () async {
                                    final id = e['id'] as String?;
                                    if (id != null) {
                                      await _eventsRefFor(lrn).doc(id).delete();
                                    }
                                  },
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
              Positioned(
                bottom: 24,
                right: 20,
                child: FloatingActionButton(
                  backgroundColor: Colors.green,
                  onPressed: () => _addEventDialog(lrn),
                  child: const Icon(Icons.add, color: Colors.white),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
