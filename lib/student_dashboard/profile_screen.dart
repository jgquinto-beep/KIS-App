import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kis_performance_tracker/components/components_barrel.dart';

class StudentProfileScreen extends StatefulWidget {
  const StudentProfileScreen({super.key});

  @override
  State<StudentProfileScreen> createState() => _StudentProfileScreenState();
}

class _StudentProfileScreenState extends State<StudentProfileScreen> {
  final ImagePicker _picker = ImagePicker();

  String? lrn;
  String? sectionId;
  String? profilePictureUrl;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      lrn = prefs.getString('lrn');
      sectionId = prefs.getString('section');
      profilePictureUrl = prefs.getString('profile_picture_url'); // keep this
    });
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> getUserData() async {
    final prefs = await SharedPreferences.getInstance();
    final lrn = prefs.getString('lrn');
    if (lrn == null) throw Exception("No LRN saved");

    final doc =
        await FirebaseFirestore.instance.collection('Students').doc(lrn).get();

    if (!doc.exists) throw Exception("Student not found");
    return doc;
  }

  Future<void> _updateStudentMapEntry(
    String studentLRN,
    Map<String, dynamic> studentData,
  ) async {
    try {
      final sectionRef = FirebaseFirestore.instance
          .collection('Sections')
          .doc(studentData['sectionId'] ?? studentData['section']);
      final sectionSnap = await sectionRef.get();

      if (!sectionSnap.exists) return;

      final data = sectionSnap.data()!;
      final List<dynamic> studentsRaw = data['students'] ?? [];

      for (int i = 0; i < studentsRaw.length; i++) {
        if (studentsRaw[i] is Map && studentsRaw[i]['lrn'] == studentLRN) {
          studentsRaw[i]['name'] = studentData['name'];
          studentsRaw[i]['email'] = studentData['email'];
          studentsRaw[i]['profile_picture_url'] =
              studentData['profile_picture_url']; // keep this
          break;
        }
      }

      await sectionRef.update({'students': studentsRaw});
    } catch (e) {
      debugPrint("⚠️ Failed to update student map in section: $e");
    }
  }

  Future<void> _changeProfilePicture() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lrn = prefs.getString('lrn');
      if (lrn == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("No LRN found in preferences")),
        );
        return;
      }

      final pickedFile = await _picker.pickImage(source: ImageSource.gallery);
      if (pickedFile == null) return;
      File file = File(pickedFile.path);

      // Get student doc directly by LRN
      final docRef = FirebaseFirestore.instance.collection('Students').doc(lrn);
      final docSnap = await docRef.get();
      if (!docSnap.exists) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("Student not found")));
        return;
      }

      final currentData = docSnap.data()!;
      final oldProfileUrl = currentData['profile_picture_url'] as String?;

      // Upload new file
      final user = FirebaseAuth.instance.currentUser;
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('profile_pictures')
          .child(
            '${user?.uid ?? lrn}_${DateTime.now().millisecondsSinceEpoch}.jpg',
          );
      await storageRef.putFile(file);
      final newDownloadUrl = await storageRef.getDownloadURL();

      // Update Firestore student document
      await docRef.update({'profile_picture_url': newDownloadUrl});

      // Delete old picture if exists
      if (oldProfileUrl != null && oldProfileUrl.isNotEmpty) {
        try {
          await FirebaseStorage.instance.refFromURL(oldProfileUrl).delete();
        } catch (e) {
          debugPrint("⚠️ Failed to delete old profile picture: $e");
        }
      }

      // Update section’s student map entry
      final updatedData = {
        ...currentData,
        'profile_picture_url': newDownloadUrl,
      };
      await _updateStudentMapEntry(lrn, updatedData);

      // Update SharedPreferences
      await prefs.setString('profile_picture_url', newDownloadUrl);

      setState(() {}); // Refresh UI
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
    return student_custom_scaffold(
      title: 'Profile',
      bodyContent: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        future: getUserData(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text("Error: ${snapshot.error}"));
          }
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(child: Text("No data found."));
          }

          final doc = snapshot.data!;
          final data = doc.data()!;
          final lrn = doc.id;
          final profileImageUrl =
              profilePictureUrl ?? data['profile_picture_url']; // keep this

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const SizedBox(height: 12),
                CircleAvatar(
                  radius: 50,
                  backgroundColor: Colors.white,
                  backgroundImage:
                      profileImageUrl != null
                          ? NetworkImage(profileImageUrl)
                          : null,
                  child:
                      profileImageUrl == null
                          ? const Icon(
                            Icons.person,
                            size: 40,
                            color: Colors.green,
                          )
                          : null,
                ),
                const SizedBox(height: 20),
                TextButton(
                  onPressed: _changeProfilePicture,
                  child: const Text("Change Profile Picture"),
                ),
                const SizedBox(height: 20),
                const Divider(color: Colors.black),
                const SizedBox(height: 10),
                buildInfoCard("Full Name", data['name'] ?? ""),
                buildInfoCard("LRN", lrn),
                buildInfoCard("Section", data['section'] ?? ""),
                buildInfoCard("Email", data['email'] ?? ""),
                const SizedBox(height: 30),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => EditProfileScreen(userData: data),
                      ),
                    );
                  },
                  icon: const Icon(Icons.edit),
                  label: const Text("Edit Information"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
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
          );
        },
      ),
    );
  }

  Widget buildInfoCard(String label, String value) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: ListTile(
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(value),
      ),
    );
  }
}

// ======================= Edit Profile Screen =======================

class EditProfileScreen extends StatefulWidget {
  final Map<String, dynamic> userData;
  const EditProfileScreen({super.key, required this.userData});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late TextEditingController nameController;
  late TextEditingController emailController;

  @override
  void initState() {
    super.initState();
    nameController = TextEditingController(text: widget.userData['name'] ?? "");
    emailController = TextEditingController(
      text: widget.userData['email'] ?? "",
    );
  }

  Future<void> updateProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final lrn = prefs.getString('lrn');
    if (lrn == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("No LRN found in preferences")),
      );
      return;
    }

    final docRef = FirebaseFirestore.instance.collection('Students').doc(lrn);
    final docSnap = await docRef.get();

    if (!docSnap.exists) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Student not found")));
      return;
    }

    final currentData = docSnap.data()!;

    // Update Firestore student document
    await docRef.update({
      'name': nameController.text.trim(),
      'email': emailController.text.trim(),
    });

    // Update the Section’s student map
    final updatedData = {
      ...currentData,
      'name': nameController.text.trim(),
      'email': emailController.text.trim(),
    };
    await _updateStudentMapEntry(lrn, updatedData);

    // Update SharedPreferences with the new data
    await prefs.setString('name', nameController.text.trim());
    await prefs.setString('email', emailController.text.trim());

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Profile updated successfully!")),
    );
    Navigator.pop(context);
  }

  Future<void> _updateStudentMapEntry(
    String studentLRN,
    Map<String, dynamic> studentData,
  ) async {
    try {
      final sectionRef = FirebaseFirestore.instance
          .collection('Sections')
          .doc(studentData['sectionId'] ?? studentData['section']);
      final sectionSnap = await sectionRef.get();

      if (!sectionSnap.exists) return;

      final data = sectionSnap.data()!;
      final List<dynamic> studentsRaw = data['students'] ?? [];

      for (int i = 0; i < studentsRaw.length; i++) {
        if (studentsRaw[i] is Map && studentsRaw[i]['lrn'] == studentLRN) {
          studentsRaw[i]['name'] = studentData['name'];
          studentsRaw[i]['email'] = studentData['email'];
          studentsRaw[i]['profile_picture_url'] =
              studentData['profile_picture_url']; // keep this field
          break;
        }
      }

      await sectionRef.update({'students': studentsRaw});
    } catch (e) {
      debugPrint("⚠️ Failed to update section student entry: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.green,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          "Edit Profile",
          style: TextStyle(color: Colors.white),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: "Full Name"),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: emailController,
              decoration: const InputDecoration(labelText: "Email"),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: updateProfile,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
              ),
              child: const Text("Save Changes"),
            ),
          ],
        ),
      ),
    );
  }
}
