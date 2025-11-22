import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kis_performance_tracker/components/components_barrel.dart';
import 'package:kis_performance_tracker/teacher_dashboard/constants/colors.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';

/// ===============================
/// 👩‍🏫 TEACHER PROFILE SCREEN
/// ===============================
class TeacherProfile extends StatefulWidget {
  const TeacherProfile({super.key});

  @override
  State<TeacherProfile> createState() => _TeacherProfileState();
}

class _TeacherProfileState extends State<TeacherProfile> {
  bool loading = true;
  Map<String, dynamic>? teacherData;
  String? teacherId;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadTeacherInfo();
  }

  Future<void> _loadTeacherInfo() async {
    final prefs = await SharedPreferences.getInstance();

    teacherId = prefs.getString('employeeId');
    final name = prefs.getString('name');
    final subject = prefs.getString('subject');
    final email = prefs.getString('email');
    final profileUrl = prefs.getString('profileUrl');
    final uid = prefs.getString('uid');
    final handledSections = prefs.getStringList('handled_sections') ?? [];

    teacherData = {
      'name': name,
      'subject': subject,
      'email': email,
      'profileUrl': profileUrl,
      'uid': uid,
      'handled_sections': handledSections,
    };

    setState(() => loading = false);
  }

  /// 🔽 Change profile picture (updates Firestore + SharedPreferences)
  Future<void> _changeProfilePicture() async {
    try {
      if (teacherId == null) return;

      final pickedFile = await _picker.pickImage(source: ImageSource.gallery);
      if (pickedFile == null) return;

      File file = File(pickedFile.path);

      // Get teacher document
      final docRef = FirebaseFirestore.instance
          .collection('Teachers')
          .doc(teacherId);
      final snapshot = await docRef.get();
      if (!snapshot.exists) return;

      final currentData = snapshot.data()!;
      final oldProfileUrl = currentData['profileUrl'] as String?;

      // Upload new file
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('profile_pictures')
          .child('${teacherId}_${DateTime.now().millisecondsSinceEpoch}.jpg');

      await storageRef.putFile(file);
      final newDownloadUrl = await storageRef.getDownloadURL();

      // Update Firestore
      await docRef.update({'profileUrl': newDownloadUrl});

      // Delete old file (optional)
      if (oldProfileUrl != null && oldProfileUrl.isNotEmpty) {
        try {
          await FirebaseStorage.instance.refFromURL(oldProfileUrl).delete();
        } catch (e) {
          debugPrint("⚠️ Failed to delete old profile picture: $e");
        }
      }

      // ✅ Update SharedPreferences cache
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('profileUrl', newDownloadUrl);

      // ✅ Update local UI data
      setState(() {
        teacherData!['profileUrl'] = newDownloadUrl;
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Profile picture updated!")));
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Error: $e")));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return teacher_custom_scaffold(
        title: "Profile",
        bodyContent: const Center(child: CircularProgressIndicator()),
      );
    }

    if (teacherData == null) {
      return teacher_custom_scaffold(
        title: "Profile",
        bodyContent: const Center(child: Text("No teacher data found.")),
      );
    }

    final List sections = teacherData!['handled_sections'] ?? [];

    return teacher_custom_scaffold(
      title: "Profile",
      bodyContent: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const SizedBox(height: 12),

            /// 👤 Profile Picture
            CircleAvatar(
              radius: 55,
              backgroundColor: Colors.white,
              backgroundImage:
                  teacherData!['profileUrl'] != null &&
                          teacherData!['profileUrl'].toString().isNotEmpty
                      ? NetworkImage(teacherData!['profileUrl'])
                      : null,
              child:
                  teacherData!['profileUrl'] == null ||
                          teacherData!['profileUrl'].toString().isEmpty
                      ? const Icon(Icons.person, size: 50, color: primaryGreen)
                      : null,
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _changeProfilePicture,
              style: TextButton.styleFrom(
                foregroundColor: Colors.white, // ✅ makes the text/icon white
              ),
              child: const Text("Change Profile Picture"),
            ),

            const SizedBox(height: 20),
            const Divider(color: Colors.black),
            const SizedBox(height: 10),

            /// 📋 Info Cards
            _infoCard("Full Name", teacherData!['name'] ?? '—'),
            _infoCard("Employee ID", teacherId ?? '—'),
            _infoCard("Subject", teacherData!['subject'] ?? '—'),
            _infoCard("Email", teacherData!['email'] ?? '—'),

            const SizedBox(height: 10),

            /// 🎓 Sections handled
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                "Sections Handled:",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child:
                  sections.isNotEmpty
                      ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children:
                            sections.map((section) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.class_,
                                      size: 20,
                                      color: primaryGreen,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      section.toString(),
                                      style: const TextStyle(fontSize: 15),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                      )
                      : const Text("— No sections assigned —"),
            ),

            const SizedBox(height: 30),

            /// ✏️ Edit Button
            ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder:
                        (_) => EditTeacherProfile(
                          teacherId: teacherId!,
                          teacherData: teacherData!,
                        ),
                  ),
                ).then((_) => _loadTeacherInfo());
              },
              icon: const Icon(Icons.edit),
              label: const Text("Edit Information"),
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoCard(String label, String value) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: ListTile(
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(value),
      ),
    );
  }
}

/// ===============================
/// ✏️ EDIT TEACHER PROFILE SCREEN
/// Updates Firestore data.
/// ===============================
class EditTeacherProfile extends StatefulWidget {
  final String teacherId;
  final Map<String, dynamic> teacherData;

  const EditTeacherProfile({
    super.key,
    required this.teacherId,
    required this.teacherData,
  });

  @override
  State<EditTeacherProfile> createState() => _EditTeacherProfileState();
}

class _EditTeacherProfileState extends State<EditTeacherProfile> {
  late TextEditingController nameController;
  late TextEditingController subjectController;

  @override
  void initState() {
    super.initState();
    nameController = TextEditingController(
      text: widget.teacherData['name'] ?? '',
    );
    subjectController = TextEditingController(
      text: widget.teacherData['subject'] ?? '',
    );
  }

  Future<void> _saveChanges() async {
    try {
      final updatedData = {
        'name': nameController.text.trim(),
        'subject': subjectController.text.trim(),
      };

      await FirebaseFirestore.instance
          .collection('Teachers')
          .doc(widget.teacherId)
          .update(updatedData);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Profile updated successfully!")),
      );

      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Error updating profile: $e")));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: primaryGreen,
        title: const Text(
          "Edit Profile",
          style: TextStyle(color: Colors.white),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _buildTextField("Full Name", nameController),
            _buildTextField("Subject", subjectController),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _saveChanges,
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryGreen,
                foregroundColor: Colors.white,
              ),
              child: const Text("Save Changes"),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField(String label, TextEditingController controller) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: TextField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }
}
