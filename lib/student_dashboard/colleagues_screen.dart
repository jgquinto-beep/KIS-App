import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kis_performance_tracker/components/components_barrel.dart';

class ColleaguesScreen extends StatelessWidget {
  const ColleaguesScreen({super.key});

  // 🧠 Step 1: Load student's sectionId from local cache (SharedPreferences)
  Future<String?> _getCurrentUserSection() async {
    final prefs = await SharedPreferences.getInstance();
    final sectionId = prefs.getString('section');
    return sectionId;
  }

  // 🧩 Step 2: Fetch colleagues list (students array) directly from the section doc
  Future<List<Map<String, dynamic>>> _getColleagues(String sectionId) async {
    final doc =
        await FirebaseFirestore.instance
            .collection("Sections")
            .doc(sectionId)
            .get();

    if (!doc.exists) return [];

    final data = doc.data()!;
    final List<dynamic> studentsRaw = data['students'] ?? [];
    return studentsRaw.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  @override
  Widget build(BuildContext context) {
    const cardStyle = TextStyle(
      fontFamily: 'Arial',
      fontSize: 13,
      color: Color.fromRGBO(63, 63, 63, 1),
    );

    return student_custom_scaffold(
      title: 'Colleagues',
      bodyContent: FutureBuilder<String?>(
        future: _getCurrentUserSection(),
        builder: (context, sectionSnapshot) {
          if (sectionSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (sectionSnapshot.hasError) {
            return Center(child: Text('Error: ${sectionSnapshot.error}'));
          }

          final sectionId = sectionSnapshot.data;
          if (sectionId == null || sectionId.isEmpty) {
            return const Center(
              child: Text('Could not determine your section.'),
            );
          }

          // 🧭 Step 3: Build colleague grid
          return FutureBuilder<List<Map<String, dynamic>>>(
            future: _getColleagues(sectionId),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(child: Text('Error: ${snapshot.error}'));
              }

              final colleagues = snapshot.data ?? [];
              if (colleagues.isEmpty) {
                return Center(
                  child: Text('No colleagues found in section $sectionId.'),
                );
              }

              // Current logged in student (to exclude from list)
              final user = FirebaseAuth.instance.currentUser;
              final currentEmail = user?.email;

              // Filter out current student
              final filtered =
                  colleagues.where((student) {
                    final email = (student['email'] ?? '').toString();
                    return email != currentEmail;
                  }).toList();

              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: GridView.builder(
                  itemCount: filtered.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 0.85,
                  ),
                  itemBuilder: (context, index) {
                    final data = filtered[index];
                    final name = (data['name'] ?? 'Unknown').toString();
                    final profileUrl = (data['profileUrl'] ?? '').toString();

                    return Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 3,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('$name tapped')),
                          );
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
                                    profileUrl.isNotEmpty
                                        ? NetworkImage(profileUrl)
                                        : null,
                                child:
                                    profileUrl.isEmpty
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
                ),
              );
            },
          );
        },
      ),
    );
  }
}
