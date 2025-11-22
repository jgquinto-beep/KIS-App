import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kis_performance_tracker/components/components_barrel.dart';
import 'package:intl/intl.dart';

class UploadActivity extends StatefulWidget {
  final bool editMode;
  final String? activityId;
  final Map<String, dynamic>? existingData;

  const UploadActivity({
    super.key,
    this.editMode = false,
    this.activityId,
    this.existingData,
  });

  @override
  State<UploadActivity> createState() => _UploadActivityState();
}

class _UploadActivityState extends State<UploadActivity> {
  final TextEditingController titleController = TextEditingController();
  final TextEditingController descriptionController = TextEditingController();
  final TextEditingController maxScoreController = TextEditingController();

  List<String> handledSections = [];
  List<String> selectedSections = [];
  String? chosenFilePath;
  String? existingFileUrl;
  bool isLoading = true;
  DateTime? selectedDeadline;

  late String employeeId;
  late String subjectId;
  late String teacherName;

  @override
  void initState() {
    super.initState();
    _loadSharedPrefs();

    if (widget.editMode && widget.existingData != null) {
      final d = widget.existingData!;
      titleController.text = d['title'] ?? '';
      descriptionController.text = d['description'] ?? '';
      selectedSections = List<String>.from(d['allowed_sections'] ?? []);
      existingFileUrl = d['fileUrl'];
      maxScoreController.text =
          (d['maxScore'] != null ? d['maxScore'].toString() : '');
      if (d['deadline'] != null) {
        selectedDeadline = (d['deadline'] as Timestamp).toDate();
      }
    }
  }

  Future<void> _loadSharedPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final sections = prefs.getStringList('handled_sections');
    final empId = prefs.getString('employeeId');
    final subjId = prefs.getString('subjectId');
    final name = prefs.getString('name');

    if (sections == null || name == null || empId == null || subjId == null) {
      debugPrint(
        "Missing shared prefs: handled_sections, employeeId, name, or subjectId",
      );
      setState(() => isLoading = false);
      return;
    }

    setState(() {
      handledSections = sections;
      employeeId = empId;
      subjectId = subjId;
      teacherName = name;
      isLoading = false;
    });
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles();
    if (result != null && result.files.single.path != null) {
      setState(() => chosenFilePath = result.files.single.path);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("File '${result.files.single.name}' selected.")),
      );
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("No file selected.")));
    }
  }

  Future<void> _pickDeadline() async {
    final now = DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: selectedDeadline ?? now,
      firstDate: now,
      lastDate: DateTime(now.year + 5),
    );
    if (pickedDate == null) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(selectedDeadline ?? now),
    );

    if (pickedTime != null) {
      setState(() {
        selectedDeadline = DateTime(
          pickedDate.year,
          pickedDate.month,
          pickedDate.day,
          pickedTime.hour,
          pickedTime.minute,
        );
      });
    }
  }

  Future<void> _uploadActivity() async {
    if (titleController.text.isEmpty ||
        selectedSections.isEmpty ||
        maxScoreController.text.isEmpty ||
        selectedDeadline == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please fill out all required fields.")),
      );
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (_) => AlertDialog(
            title: Text(widget.editMode ? "Confirm Update" : "Confirm Upload"),
            content: Text(
              widget.editMode
                  ? "Update this activity with the new information?"
                  : "Upload this new activity?",
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text("Cancel"),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo),
                child: Text(widget.editMode ? "Update" : "Upload"),
              ),
            ],
          ),
    );

    if (confirm != true) return;

    try {
      String fileUrl = existingFileUrl ?? '';

      // Upload new file if selected
      if (chosenFilePath != null) {
        if (existingFileUrl != null && existingFileUrl!.isNotEmpty) {
          try {
            await FirebaseStorage.instance
                .refFromURL(existingFileUrl!)
                .delete();
          } catch (_) {}
        }

        final file = File(chosenFilePath!);
        final filename = file.path.split('/').last;
        final storagePath = 'teachers/$employeeId/activities/$filename';
        final ref = FirebaseStorage.instance.ref().child(storagePath);
        await ref.putFile(file);
        fileUrl = await ref.getDownloadURL();
      }

      final activityId =
          widget.activityId ??
          FirebaseFirestore.instance.collection('x').doc().id;

      final activityData = {
        'title': titleController.text,
        'description': descriptionController.text,
        'fileUrl': fileUrl,
        'uploadDate': FieldValue.serverTimestamp(),
        'allowed_sections': selectedSections,
        'subjectId': subjectId,
        'teacherName': teacherName,
        'deadline': Timestamp.fromDate(selectedDeadline!), // ✅
        'maxScore': int.tryParse(maxScoreController.text) ?? 0, // ✅
      };

      final teacherRef = FirebaseFirestore.instance
          .collection('Teachers')
          .doc(employeeId)
          .collection('activities')
          .doc(activityId);

      await teacherRef.set(activityData, SetOptions(merge: true));

      // Section data
      final sectionActivityData = Map<String, dynamic>.from(activityData)
        ..remove('allowed_sections');

      // Handle removed sections when editing
      if (widget.editMode && widget.existingData != null) {
        final oldSections = List<String>.from(
          widget.existingData?['allowed_sections'] ?? [],
        );
        final removedSections =
            oldSections.where((s) => !selectedSections.contains(s)).toList();

        for (final section in removedSections) {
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

      // Write to all selected sections
      for (final section in selectedSections) {
        final sectionActRef = FirebaseFirestore.instance
            .collection('Sections')
            .doc(section)
            .collection('subjects')
            .doc(subjectId)
            .collection('Activities')
            .doc(activityId);

        await sectionActRef.set(sectionActivityData);

        // Pre-create empty submissions using cached roster (Sections.{sectionId}.students array)
        final sectionSnap =
            await FirebaseFirestore.instance
                .collection('Sections')
                .doc(section)
                .get();

        final students =
            (sectionSnap.data()?['students'] as List<dynamic>? ?? [])
                .cast<Map<String, dynamic>>();

        for (final student in students) {
          final lrn = (student['lrn'] ?? '').toString();
          final name = (student['name'] ?? lrn).toString();

          await sectionActRef.collection('Submissions').doc(lrn).set({
            "studentName": name,
            "fileUrl": "",
            "textAnswer": "",
            "submittedAt": null,
            "score": null,
            "locked": true, // default locked after deadline; teacher can reopen
          }, SetOptions(merge: true));
        }
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.editMode
                ? "Activity updated successfully."
                : "Activity uploaded successfully.",
          ),
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Operation failed: $e")));
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;

    return teacher_custom_scaffold(
      title: widget.editMode ? "Edit Activity" : "Upload Activity",
      bodyContent:
          isLoading
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                padding: const EdgeInsets.only(top: 20),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: screenHeight - 100),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildTextField(
                          controller: titleController,
                          label: "Activity Title",
                          icon: Icons.title,
                        ),
                        const SizedBox(height: 16),
                        _buildTextField(
                          controller: descriptionController,
                          label: "Description (optional)",
                          icon: Icons.description,
                          maxLines: 3,
                        ),
                        const SizedBox(height: 16),
                        _buildTextField(
                          controller: maxScoreController,
                          label: "Max Score",
                          icon: Icons.score,
                          keyboardType: TextInputType.number,
                        ),
                        const SizedBox(height: 16),

                        // Deadline picker
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              selectedDeadline != null
                                  ? "Deadline: ${DateFormat('MMM dd, yyyy – hh:mm a').format(selectedDeadline!)}"
                                  : "Select Deadline",
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            TextButton(
                              onPressed: _pickDeadline,
                              child: const Text("Pick Date & Time"),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),

                        // Section selection
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              "Select Section",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  selectedSections = [...handledSections];
                                });
                              },
                              child: const Text("Add All"),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 12,
                          children:
                              handledSections.map((section) {
                                final isSelected = selectedSections.contains(
                                  section,
                                );
                                return ChoiceChip(
                                  label: Text(section),
                                  selected: isSelected,
                                  selectedColor: const Color(0xFF1E40AF),
                                  labelStyle: TextStyle(
                                    color:
                                        isSelected
                                            ? Colors.white
                                            : Colors.black87,
                                  ),
                                  onSelected: (_) {
                                    setState(() {
                                      isSelected
                                          ? selectedSections.remove(section)
                                          : selectedSections.add(section);
                                    });
                                  },
                                );
                              }).toList(),
                        ),
                        const SizedBox(height: 24),

                        GestureDetector(
                          onTap: _pickFile,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.black54),
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.attach_file,
                                  color: Colors.black54,
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  chosenFilePath != null
                                      ? chosenFilePath!.split('/').last
                                      : existingFileUrl != null
                                      ? existingFileUrl!.split('/').last
                                      : "Choose file",
                                  style: const TextStyle(fontSize: 15),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 32),
                        Center(
                          child: ElevatedButton(
                            onPressed: _uploadActivity,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.indigo,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 80,
                                vertical: 16,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(30),
                              ),
                            ),
                            child: Text(
                              widget.editMode
                                  ? "Update Activity"
                                  : "Upload Activity",
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
              ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        prefixIcon: Icon(icon, color: const Color(0xFF1E40AF)),
        labelText: label,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        focusedBorder: const OutlineInputBorder(
          borderSide: BorderSide(color: Color(0xFF1E40AF), width: 2),
        ),
      ),
    );
  }
}
