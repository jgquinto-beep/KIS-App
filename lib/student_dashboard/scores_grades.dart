import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:kis_performance_tracker/components/student_custom_scaffold.dart';

class ScoresAndGradesScreen extends StatefulWidget {
  const ScoresAndGradesScreen({super.key});

  @override
  State<ScoresAndGradesScreen> createState() => _ScoresAndGradesScreenState();
}

class _ScoresAndGradesScreenState extends State<ScoresAndGradesScreen> {
  String? studentLRN;
  String? sectionId;
  String? selectedSubjectId;
  String? selectedSubjectName;

  List<Map<String, dynamic>> subjects = [];
  List<Map<String, dynamic>> quizScores = [];
  List<Map<String, dynamic>> activityScores = [];

  final quizWeight = 0.4;
  final activityWeight = 0.6;

  bool loading = true;

  @override
  void initState() {
    super.initState();
    _loadStudentInfo();
  }

  Future<void> _loadStudentInfo() async {
    final prefs = await SharedPreferences.getInstance();
    studentLRN = prefs.getString('lrn');
    sectionId = prefs.getString('section');

    if (studentLRN != null && sectionId != null) {
      await _loadSubjects();
    } else {
      setState(() => loading = false);
    }
  }

  /// 🔹 Fetch the list of subjects under the student's section
  Future<void> _loadSubjects() async {
    final subjectSnap =
        await FirebaseFirestore.instance
            .collection('Sections')
            .doc(sectionId)
            .collection('subjects')
            .get();

    subjects =
        subjectSnap.docs.map((doc) {
          final data = doc.data();
          return {
            'id': doc.id,
            'subject': data['subject'] ?? 'Unknown',
            'teacherName': data['teacherName'] ?? 'Unknown',
          };
        }).toList();

    if (subjects.isNotEmpty) {
      selectedSubjectId = subjects.first['id'];
      selectedSubjectName = subjects.first['subject'];
      await _loadScores();
    }

    setState(() => loading = false);
  }

  /// 🔹 Load the student's scores for quizzes and activities
  Future<void> _loadScores() async {
    if (studentLRN == null || sectionId == null || selectedSubjectId == null) {
      return;
    }

    quizScores.clear();
    activityScores.clear();

    final activitiesSnap =
        await FirebaseFirestore.instance
            .collection('Sections')
            .doc(sectionId)
            .collection('subjects')
            .doc(selectedSubjectId)
            .collection('Activities')
            .get();

    for (var actDoc in activitiesSnap.docs) {
      final actData = actDoc.data();
      final title = actData['title'] ?? 'Untitled';
      final type = (actData['type'] ?? 'activity').toLowerCase();
      final maxScore = (actData['maxScore'] ?? 100).toDouble();

      // 🔸 Get student submission
      final submissionSnap =
          await actDoc.reference
              .collection('Submissions')
              .doc(studentLRN)
              .get();

      if (submissionSnap.exists) {
        final subData = submissionSnap.data()!;
        final score = (subData['score'] ?? 0).toDouble();
        final submittedAt = subData['submittedAt'] ?? '';

        final entry = {
          'title': title,
          'score': score,
          'outOf': maxScore,
          'timestamp': submittedAt,
        };

        if (type == 'quiz') {
          quizScores.add(entry);
        } else {
          activityScores.add(entry);
        }
      }
    }

    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return student_custom_scaffold(
        title: "Scores & Grades",
        bodyContent: const Center(child: CircularProgressIndicator()),
      );
    }

    return student_custom_scaffold(
      title: "Scores & Grades",
      bodyContent: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildSubjectDropdown(),
                    const SizedBox(height: 20),
                    _buildScoreBox(
                      title: "Quizzes",
                      table: _buildDataTable(quizScores),
                    ),
                    const SizedBox(height: 20),
                    _buildScoreBox(
                      title: "Activities",
                      table: _buildDataTable(activityScores),
                    ),
                    const SizedBox(height: 20),
                    _buildScoreBox(
                      title: "Overall Grade",
                      table: _buildCompilationTable(),
                    ),
                    const SizedBox(height: 50),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// 🧩 Subject dropdown selector
  Widget _buildSubjectDropdown() {
    return DropdownButtonHideUnderline(
      child: DropdownButton2<String>(
        value: selectedSubjectId,
        isExpanded: true,
        items:
            subjects
                .map(
                  (subject) => DropdownMenuItem<String>(
                    value: subject['id'],
                    child: Text(subject['subject']),
                  ),
                )
                .toList(),
        onChanged: (value) async {
          setState(() {
            selectedSubjectId = value;
            loading = true;
          });
          await _loadScores();
          setState(() => loading = false);
        },
        buttonStyleData: ButtonStyleData(
          height: 55,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.green.shade700, width: 2),
            borderRadius: BorderRadius.circular(12),
            color: Colors.white,
          ),
        ),
        iconStyleData: const IconStyleData(
          icon: Icon(Icons.arrow_drop_down, color: Colors.black, size: 28),
        ),
      ),
    );
  }

  /// 📋 Table for Quizzes or Activities
  Widget _buildDataTable(List<Map<String, dynamic>> data) {
    if (data.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(8.0),
        child: Text("No submissions yet", style: TextStyle(color: Colors.grey)),
      );
    }

    return DataTable(
      headingRowColor: WidgetStateProperty.all(Colors.green[100]),
      border: TableBorder.all(color: Colors.grey.shade300),
      columns: const [
        DataColumn(label: Text("Title")),
        DataColumn(label: Text("Score")),
        DataColumn(label: Text("Submitted")),
      ],
      rows:
          data
              .map(
                (d) => DataRow(
                  cells: [
                    DataCell(Text(d['title'])),
                    DataCell(Text("${d['score']}/${d['outOf']}")),
                    DataCell(Text(d['timestamp'].toString())),
                  ],
                ),
              )
              .toList(),
    );
  }

  /// 🧮 Compiled Weighted Grades
  Widget _buildCompilationTable() {
    double totalQuizScore = quizScores.fold(
      0.0,
      (sum, q) => sum + (q['score'] ?? 0.0),
    );
    double totalQuizOutOf = quizScores.fold(
      0.0,
      (sum, q) => sum + (q['outOf'] ?? 0.0),
    );

    double totalActScore = activityScores.fold(
      0.0,
      (sum, a) => sum + (a['score'] ?? 0.0),
    );
    double totalActOutOf = activityScores.fold(
      0.0,
      (sum, a) => sum + (a['outOf'] ?? 0.0),
    );

    double quizAvg =
        totalQuizOutOf > 0 ? (totalQuizScore / totalQuizOutOf) * 100 : 0;
    double actAvg =
        totalActOutOf > 0 ? (totalActScore / totalActOutOf) * 100 : 0;

    int quizWeighted = (quizAvg * quizWeight).round();
    int actWeighted = (actAvg * activityWeight).round();
    int finalGrade = quizWeighted + actWeighted;

    return DataTable(
      headingRowColor: WidgetStateProperty.all(Colors.green[100]),
      border: TableBorder.all(color: Colors.grey.shade300),
      columns: const [
        DataColumn(label: Text("Quiz")),
        DataColumn(label: Text("Activity")),
        DataColumn(label: Text("Final Grade")),
      ],
      rows: [
        DataRow(
          cells: [
            DataCell(Text("$quizWeighted%")),
            DataCell(Text("$actWeighted%")),
            DataCell(Text("$finalGrade%")),
          ],
        ),
      ],
    );
  }

  /// 🧱 Styled container for score tables
  Widget _buildScoreBox({required String title, required Widget table}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 6,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.green,
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(scrollDirection: Axis.horizontal, child: table),
        ],
      ),
    );
  }
}
