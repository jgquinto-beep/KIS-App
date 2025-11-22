import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kis_performance_tracker/components/components_barrel.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';

class UploadModule extends StatefulWidget {
  final bool editMode;
  final String? moduleId;
  final Map<String, dynamic>? existingData;

  const UploadModule({
    super.key,
    this.editMode = false,
    this.moduleId,
    this.existingData,
  });

  @override
  State<UploadModule> createState() => _UploadModuleScreenState();
}

class _UploadModuleScreenState extends State<UploadModule> {
  final TextEditingController titleController = TextEditingController();
  final TextEditingController descriptionController = TextEditingController();
  List<String> handledSections = [];
  List<String> selectedSections = [];
  String? chosenFilePath;
  bool isLoading = true;

  late String employeeId;
  late String subjectId;
  late String teacherName;

  @override
  void initState() {
    super.initState();
    _loadSharedPrefs();

    // Prefill if editing
    if (widget.editMode && widget.existingData != null) {
      final data = widget.existingData!;
      titleController.text = data['title'] ?? '';
      descriptionController.text = data['description'] ?? '';
      selectedSections = List<String>.from(data['allowed_sections'] ?? []);
      chosenFilePath = null; // No new file selected yet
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
        "Missing shared prefs: handled_sections, employeeId, or subjectId",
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

  Future<void> _uploadModule() async {
    if (titleController.text.isEmpty ||
        selectedSections.isEmpty ||
        (chosenFilePath == null && !widget.editMode)) {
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
                  ? "Update this module with the new information?"
                  : "Upload this new module?",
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
      String downloadUrl = widget.existingData?['fileUrl'] ?? '';

      // If a new file is chosen, delete old and upload new one
      if (chosenFilePath != null) {
        if (downloadUrl.isNotEmpty) {
          try {
            final oldRef = FirebaseStorage.instance.refFromURL(downloadUrl);
            await oldRef.delete();
          } catch (_) {}
        }

        final file = File(chosenFilePath!);
        final filename = file.path.split('/').last;
        final storagePath = 'teachers/$employeeId/modules/$filename';
        final ref = FirebaseStorage.instance.ref().child(storagePath);
        await ref.putFile(file);
        downloadUrl = await ref.getDownloadURL();
      }

      final moduleId =
          widget.moduleId ??
          FirebaseFirestore.instance.collection('x').doc().id;

      final moduleData = {
        'title': titleController.text,
        'description': descriptionController.text,
        'fileUrl': downloadUrl,
        'uploadDate': FieldValue.serverTimestamp(),
        'allowed_sections': selectedSections,
        'subjectId': subjectId,
        'teacherName': teacherName,
      };

      final teacherRef = FirebaseFirestore.instance
          .collection('Teachers')
          .doc(employeeId)
          .collection('lessons')
          .doc(moduleId);

      await teacherRef.set(moduleData);

      // 🔧 Handle section updates
      final sectionModuleData = Map<String, dynamic>.from(moduleData)
        ..remove('allowed_sections');

      // 🔧 If editing: clean up sections that were removed (remove from Firestore only)
      if (widget.editMode && widget.existingData != null) {
        final oldSections = List<String>.from(
          widget.existingData?['allowed_sections'] ?? [],
        );
        final removedSections =
            oldSections.where((s) => !selectedSections.contains(s)).toList();

        for (final section in removedSections) {
          // Only delete from Firestore, not from Firebase Storage
          await FirebaseFirestore.instance
              .collection('Sections')
              .doc(section)
              .collection('subjects')
              .doc(subjectId)
              .collection('Modules')
              .doc(moduleId)
              .delete()
              .catchError((_) {});
        }
      }

      // 🔧 Re-upload to selected sections (new or existing)
      for (final section in selectedSections) {
        final sectionRef = FirebaseFirestore.instance
            .collection('Sections')
            .doc(section)
            .collection('subjects')
            .doc(subjectId)
            .collection('Modules')
            .doc(moduleId);
        await sectionRef.set(sectionModuleData);
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.editMode
                ? "Module updated successfully."
                : "Module uploaded successfully.",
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
      title: "Upload Module",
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
                          label: "Module Title",
                          icon: Icons.title,
                        ),
                        const SizedBox(height: 16),
                        _buildTextField(
                          controller: descriptionController,
                          label: "Description (optional)",
                          icon: Icons.description,
                          maxLines: 3,
                        ),
                        const SizedBox(height: 24),

                        /// Section Selection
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
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  visualDensity: VisualDensity.compact,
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

                        /// File Picker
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
                                      : "Choose file",
                                  style: const TextStyle(fontSize: 15),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 32),

                        /// Upload Button
                        Center(
                          child: ElevatedButton(
                            onPressed: _uploadModule,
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
                              elevation: 4,
                            ),
                            child: Text(
                              widget.editMode
                                  ? "Update Module"
                                  : "Upload Module",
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
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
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
