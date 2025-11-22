import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kis_performance_tracker/components/components_barrel.dart';
import 'package:kis_performance_tracker/student_dashboard/subject_screens/quiz_module/quizmodule_barrel.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

class SubjectScreen extends StatefulWidget {
  final String sectionId;
  final String subjectId;

  const SubjectScreen({
    super.key,
    required this.sectionId,
    required this.subjectId,
  });

  @override
  State<SubjectScreen> createState() => _SubjectScreenState();
}

class _SubjectScreenState extends State<SubjectScreen> {
  String? currentLrn;

  @override
  void initState() {
    super.initState();
    _loadLrn();
  }

  Future<void> _loadLrn() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      currentLrn = prefs.getString('lrn');
    });
  }

  String get subjectDisplayName => widget.subjectId.split('_').first;

  DocumentReference<Map<String, dynamic>> get _subjectDoc => FirebaseFirestore
      .instance
      .collection("Sections")
      .doc(widget.sectionId)
      .collection("subjects")
      .doc(widget.subjectId);

  Stream<QuerySnapshot<Map<String, dynamic>>> _modulesStream() =>
      _subjectDoc.collection("Modules").orderBy("uploadDate").snapshots();

  Stream<QuerySnapshot<Map<String, dynamic>>> _activitiesStream() =>
      _subjectDoc.collection("Activities").orderBy("uploadDate").snapshots();

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: student_custom_scaffold(
        title: subjectDisplayName.toUpperCase(),
        bodyContent: Column(
          children: [
            _tabBar(),
            Expanded(
              child: TabBarView(
                children: [_buildModuleList(), _buildActivityList()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabBar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: primaryColor, width: 1.5),
      ),
      child: TabBar(
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: BoxDecoration(
          color: primaryColor,
          borderRadius: BorderRadius.circular(25),
        ),
        labelColor: Colors.white,
        unselectedLabelColor: primaryColor,
        labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        tabs: const [Tab(text: "Modules"), Tab(text: "Activities")],
      ),
    );
  }

  Widget _buildModuleList() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _modulesStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Text("Error loading modules: ${snapshot.error}"),
          );
        }

        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return const Center(child: Text("No modules uploaded yet."));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data();
            final title = data["title"] ?? "Untitled Module";
            final fileUrl = data["fileUrl"] ?? "";
            final fileName = extractFileName(fileUrl);
            final uploadDate = (data["uploadDate"] as Timestamp?)?.toDate();
            final formattedDate =
                uploadDate != null
                    ? "Added: ${DateFormat('yyyy-MM-dd').format(uploadDate)}"
                    : "Added: Unknown";

            return ContentCard(
              sectionId: widget.sectionId,
              subjectId: widget.subjectId,
              activityId: docs[index].id,
              title: title,
              file: fileName,
              date: formattedDate,
              previewIcon: Icons.menu_book,
              showAnswerButton: false,
              fileUrl: fileUrl,
              currentLrn: currentLrn,
              showSubmissionStatus: false,
              deadline: null,
            );
          },
        );
      },
    );
  }

  Widget _buildActivityList() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _activitiesStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Text("Error loading activities: ${snapshot.error}"),
          );
        }

        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return const Center(child: Text("No activities uploaded yet."));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data();
            final title = data["title"] ?? "Untitled Activity";
            final fileUrl = data["fileUrl"] ?? "";
            final fileName =
                fileUrl.isNotEmpty
                    ? Uri.decodeComponent(
                      Uri.parse(fileUrl).pathSegments.last.split('%2F').last,
                    )
                    : "No file attached";
            final deadline = (data["deadline"] as Timestamp?)?.toDate();
            final formattedDeadline =
                deadline != null
                    ? "Deadline: ${DateFormat('yyyy-MM-dd').format(deadline)}"
                    : "No deadline";
            final isQuiz = (data["type"]?.toString().toLowerCase() ?? "")
                .contains("quiz");

            return ContentCard(
              sectionId: widget.sectionId,
              subjectId: widget.subjectId,
              activityId: docs[index].id,
              title: title,
              file: fileName,
              date: formattedDeadline,
              previewIcon: isQuiz ? Icons.quiz : Icons.assignment,
              showAnswerButton: true,
              fileUrl: fileUrl,
              currentLrn: currentLrn,
              showSubmissionStatus: true,
              deadline: deadline, // pass for missed chip logic
            );
          },
        );
      },
    );
  }
}

class ContentCard extends StatelessWidget {
  final String sectionId;
  final String subjectId;
  final String activityId;
  final String title;
  final String file;
  final String date;
  final IconData previewIcon;
  final bool showAnswerButton;
  final String fileUrl;
  final String? currentLrn;
  final bool showSubmissionStatus;
  final DateTime? deadline;

  const ContentCard({
    super.key,
    required this.sectionId,
    required this.subjectId,
    required this.activityId,
    required this.title,
    required this.file,
    required this.date,
    required this.previewIcon,
    required this.showAnswerButton,
    required this.fileUrl,
    required this.currentLrn,
    this.showSubmissionStatus = false,
    this.deadline,
  });

  Future<Map<String, dynamic>?> _fetchSubmission() async {
    if (currentLrn == null) return null;
    final doc =
        await FirebaseFirestore.instance
            .collection("Sections")
            .doc(sectionId)
            .collection("subjects")
            .doc(subjectId)
            .collection("Activities")
            .doc(activityId)
            .collection("Submissions")
            .doc(currentLrn)
            .get();
    return doc.exists ? doc.data() : null;
  }

  @override
  Widget build(BuildContext context) {
    if (!showSubmissionStatus) {
      return _buildCardWithContent(context, null);
    }

    return FutureBuilder<Map<String, dynamic>?>(
      future: _fetchSubmission(),
      builder: (context, snap) {
        final submission = snap.data;

        // Determine status: Submitted, Not submitted, or Missed (deadline passed + no submission)
        final hasSubmission =
            submission != null &&
            (submission['submittedAt'] as Timestamp?) != null;

        final missed =
            (deadline != null &&
                DateTime.now().isAfter(deadline!) &&
                !hasSubmission);

        Widget statusChip;
        if (snap.connectionState == ConnectionState.waiting) {
          statusChip = const Chip(
            label: Text("Loading..."),
            backgroundColor: Colors.grey,
          );
        } else if (missed) {
          statusChip = Chip(
            label: const Text("Missed"),
            backgroundColor: Colors.red.shade50,
            labelStyle: const TextStyle(color: Colors.redAccent),
            side: const BorderSide(color: Colors.redAccent),
          );
        } else if (hasSubmission) {
          statusChip = const Chip(
            label: Text("Submitted"),
            backgroundColor: Colors.greenAccent,
          );
        } else {
          statusChip = Chip(
            label: const Text("Not submitted"),
            backgroundColor: Colors.grey.shade100,
          );
        }

        return Stack(
          children: [
            _buildCardWithContent(context, statusChip),
            Positioned(
              top: 8,
              right: 12,
              child: Transform.scale(scale: 0.9, child: statusChip),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCardWithContent(BuildContext context, Widget? statusChip) {
    return Card(
      elevation: 5,
      shadowColor: Colors.black26,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      margin: const EdgeInsets.only(bottom: 18),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 90,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [accentColor, primaryColor],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                ),
              ),
              child: Center(
                child: Icon(previewIcon, color: Colors.white, size: 40),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 4),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      date,
                      style: const TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                    Text(
                      file,
                      style: const TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        _pillButton(
                          context,
                          label: "Download",
                          icon: Icons.download,
                          onTap: () => downloadFile(context, fileUrl, file),
                        ),
                        if (showAnswerButton) const SizedBox(width: 8),
                        if (showAnswerButton)
                          _pillButton(
                            context,
                            label: "Answer",
                            icon: Icons.edit,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder:
                                      (_) => ActivityViewerScreen(
                                        sectionId: sectionId,
                                        subjectId: subjectId,
                                        activityId: activityId,
                                      ),
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pillButton(
    BuildContext context, {
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label, style: const TextStyle(fontSize: 14)),
      style: ElevatedButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: primaryColor,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
    );
  }
}
