import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kis_performance_tracker/components/components_barrel.dart';
import 'package:kis_performance_tracker/teacher_dashboard/upload_module.dart';

class MyModules extends StatefulWidget {
  const MyModules({super.key});

  @override
  State<MyModules> createState() => _MyModulesState();
}

class _MyModulesState extends State<MyModules> {
  bool isLoading = true;
  late String employeeId;
  List<Map<String, dynamic>> modules = [];

  @override
  void initState() {
    super.initState();
    _loadModules();
  }

  Future<void> _loadModules() async {
    final prefs = await SharedPreferences.getInstance();
    employeeId = prefs.getString('employeeId') ?? '';

    if (employeeId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("No employee ID found. Please log in again."),
        ),
      );
      setState(() => isLoading = false);
      return;
    }

    final snapshot =
        await FirebaseFirestore.instance
            .collection('Teachers')
            .doc(employeeId)
            .collection('lessons')
            .orderBy('uploadDate', descending: true)
            .get();

    setState(() {
      modules =
          snapshot.docs.map((doc) {
            final data = doc.data();
            data['id'] = doc.id;
            return data;
          }).toList();
      isLoading = false;
    });
  }

  Future<void> _confirmDelete(String moduleId, String fileUrl) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text("Confirm Delete"),
            content: const Text("Are you sure you want to delete this module?"),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text("Cancel"),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: const Text("Delete"),
              ),
            ],
          ),
    );

    if (confirm == true) {
      try {
        final moduleSnap =
            await FirebaseFirestore.instance
                .collection('Teachers')
                .doc(employeeId)
                .collection('lessons')
                .doc(moduleId)
                .get();

        if (moduleSnap.exists) {
          final data = moduleSnap.data()!;
          final allowedSections = List<String>.from(
            data['allowed_sections'] ?? [],
          );

          // 🔧 Delete all copies from sections
          final subjectId = data['subjectId'];
          if (subjectId != null && subjectId.toString().isNotEmpty) {
            for (final section in allowedSections) {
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
        }

        // Delete from teacher's collection
        await FirebaseFirestore.instance
            .collection('Teachers')
            .doc(employeeId)
            .collection('lessons')
            .doc(moduleId)
            .delete();

        // Delete from storage
        await FirebaseStorage.instance.refFromURL(fileUrl).delete();

        setState(() {
          modules.removeWhere((m) => m['id'] == moduleId);
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Module deleted successfully.")),
        );
      } catch (e) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Failed to delete module: $e")));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return teacher_custom_scaffold(
      title: "Modules",
      bodyContent:
          isLoading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                children: [
                  // The list area
                  Expanded(
                    child:
                        modules.isEmpty
                            ? const Center(
                              child: Text(
                                "No modules uploaded yet.",
                                style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.black54,
                                ),
                              ),
                            )
                            : ListView.separated(
                              padding: const EdgeInsets.all(16),
                              itemCount: modules.length,
                              separatorBuilder:
                                  (_, __) => const SizedBox(height: 16),
                              itemBuilder: (context, index) {
                                final module = modules[index];
                                return Card(
                                  elevation: 3,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Stack(
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              module['title'] ?? '',
                                              style: const TextStyle(
                                                fontSize: 20,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.indigo,
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            Text(module['description'] ?? ''),
                                            const SizedBox(height: 6),
                                            GestureDetector(
                                              onTap: () {},
                                              child: Text(
                                                module['fileUrl'] != null
                                                    ? Uri.decodeFull(
                                                          module['fileUrl'] // Decode the URL
                                                              .toString()
                                                              .split('o/')
                                                              .last,
                                                        ) // Get the part after 'o/' which includes the path
                                                        .split('?')
                                                        .first // Remove query parameters (after '?')
                                                        .split('/')
                                                        .last // Get the last part, which is the file name
                                                    : "No file",
                                                style: const TextStyle(
                                                  color: Colors.grey,
                                                  decoration:
                                                      TextDecoration.underline,
                                                ),
                                              ),
                                            ),

                                            const SizedBox(height: 6),
                                            Text(
                                              "Uploaded: ${module['uploadDate']?.toDate()?.toString().split('.')[0] ?? 'Unknown'}",
                                              style: const TextStyle(
                                                fontSize: 13,
                                                color: Colors.black54,
                                              ),
                                            ),
                                            if (module['allowed_sections'] !=
                                                null)
                                              Wrap(
                                                spacing: 6,
                                                children:
                                                    List<String>.from(
                                                          module['allowed_sections'],
                                                        )
                                                        .map(
                                                          (s) => Chip(
                                                            label: Text(s),
                                                            backgroundColor:
                                                                const Color(
                                                                  0xFF1E40AF,
                                                                ),
                                                            labelStyle:
                                                                const TextStyle(
                                                                  color:
                                                                      Colors
                                                                          .white,
                                                                ),
                                                          ),
                                                        )
                                                        .toList(),
                                              ),
                                            const SizedBox(height: 40),
                                          ],
                                        ),
                                      ),
                                      Positioned(
                                        bottom: 8,
                                        right: 8,
                                        child: Row(
                                          children: [
                                            IconButton(
                                              icon: const Icon(
                                                Icons.edit,
                                                color: Colors.blueAccent,
                                              ),
                                              onPressed: () {
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                    builder:
                                                        (_) => UploadModule(
                                                          editMode: true,
                                                          moduleId:
                                                              module['id'], // ✅
                                                          existingData: module,
                                                        ),
                                                  ),
                                                ).then((_) => _loadModules());
                                              },
                                            ),
                                            IconButton(
                                              icon: const Icon(
                                                Icons.delete,
                                                color: Colors.redAccent,
                                              ),
                                              onPressed:
                                                  () => _confirmDelete(
                                                    module['id'],
                                                    module['fileUrl'],
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                  ),

                  // ✅ Always visible upload button at bottom
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const UploadModule(),
                          ),
                        ).then((_) => _loadModules());
                      },
                      icon: const Icon(Icons.upload_file),
                      label: const Text("Upload New Module"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.indigo,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 20),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 3,
                        minimumSize: const Size.fromHeight(60),
                      ),
                    ),
                  ),
                ],
              ),
    );
  }
}
