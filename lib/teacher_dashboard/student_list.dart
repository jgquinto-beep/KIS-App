import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kis_performance_tracker/components/components_barrel.dart';

class StudentList extends StatelessWidget {
  final String sectionId;
  const StudentList({super.key, required this.sectionId});

  // ✅ Supports 'students' stored as a List<Map<String, dynamic>>
  Future<List<Map<String, dynamic>>> _getStudents() async {
    final doc =
        await FirebaseFirestore.instance
            .collection("Sections")
            .doc(sectionId)
            .get();

    if (!doc.exists) return [];
    final data = doc.data()!;
    final studentsRaw = data['students'];

    // Safely handle unexpected data types
    if (studentsRaw == null || studentsRaw is! List) return [];

    // Convert to a list of maps
    return studentsRaw
        .whereType<Map>() // only maps
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    const cardStyle = TextStyle(
      fontFamily: 'Arial',
      fontSize: 13,
      color: Color.fromRGBO(63, 63, 63, 1),
    );

    return teacher_custom_scaffold(
      title: 'Students in $sectionId',
      bodyContent: FutureBuilder<List<Map<String, dynamic>>>(
        future: _getStudents(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final students = snapshot.data ?? [];
          if (students.isEmpty) {
            return Center(child: Text('No students found in $sectionId.'));
          }

          return GridView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: students.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.85,
            ),
            itemBuilder: (context, index) {
              final data = students[index];
              final name =
                  (data['name'] ?? data['lrn'] ?? 'Unknown').toString();

              // ✅ Fixed profile picture access
              final rawUrl = data['profile_picture_url'] ?? data['profileUrl'];
              final profileImageUrl =
                  (rawUrl == null || rawUrl.toString().trim().isEmpty)
                      ? null
                      : rawUrl.toString();

              return Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 4,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text('$name tapped')));
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircleAvatar(
                          radius: 40,
                          backgroundColor: Colors.grey.shade200,
                          backgroundImage:
                              profileImageUrl != null
                                  ? NetworkImage(profileImageUrl)
                                  : null,
                          child:
                              profileImageUrl == null
                                  ? Icon(
                                    Icons.person,
                                    size: 40,
                                    color: Colors.grey.shade600,
                                  )
                                  : null,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          name,
                          style: cardStyle,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
