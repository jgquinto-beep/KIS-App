import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kis_performance_tracker/teacher_dashboard/quiz_system/quiz_models.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:intl/intl.dart';
import 'package:kis_performance_tracker/components/components_barrel.dart';

class CreateQuiz extends StatefulWidget {
  final bool editMode;
  final String? activityId;
  final Map<String, dynamic>? existingData;

  const CreateQuiz({
    super.key,
    this.editMode = false,
    this.activityId,
    this.existingData,
  });

  @override
  State<CreateQuiz> createState() => _CreateQuizState();
}

class _CreateQuizState extends State<CreateQuiz> {
  // Controllers
  final TextEditingController titleController = TextEditingController();
  final TextEditingController instructionsController = TextEditingController();
  final TextEditingController maxScoreController = TextEditingController();
  final TextEditingController timeLimitController =
      TextEditingController(); // minutes

  // Sections & state
  List<String> handledSections = [];
  List<String> selectedSections = [];
  bool isLoading = true;
  bool isSaving = false;

  // meta
  late String employeeId;
  late String subjectId;
  late String teacherName;

  // deadline
  DateTime? selectedDeadline;

  // Quiz data
  List<QuizQuestion> questions = [];

  // Local helper
  final _uuid = const Uuid();

  @override
  void initState() {
    super.initState();
    _loadSharedPrefs();
    if (widget.editMode && widget.existingData != null) {
      _hydrateFromExisting(widget.existingData!);
    }
  }

  void _hydrateFromExisting(Map<String, dynamic> d) {
    titleController.text = d['title'] ?? '';
    instructionsController.text = d['description'] ?? d['instructions'] ?? '';
    selectedSections = List<String>.from(d['allowed_sections'] ?? []);
    maxScoreController.text =
        (d['maxScore'] != null ? d['maxScore'].toString() : '');
    if (d['deadline'] != null) {
      final ts = d['deadline'];
      if (ts is Timestamp) selectedDeadline = ts.toDate();
    }
    // timeLimit if present (stored in minutes)
    if (d['timeLimit'] != null) {
      timeLimitController.text = d['timeLimit'].toString();
    }
    // questions may be in 2 shapes: full map or already model list
    final qmaps = (d['questions'] ?? []) as List? ?? [];
    questions =
        qmaps.map((q) {
          final m = Map<String, dynamic>.from(q as Map);
          return QuizQuestion.fromMap(m);
        }).toList();
  }

  Future<void> _loadSharedPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final sections = prefs.getStringList('handled_sections');
    final empId = prefs.getString('employeeId');
    final subjId =
        prefs.getString('subjectId') ??
        prefs.getString('teacherSubjectId'); // support both keys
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

  // -------------------------
  // Deadline picker
  // -------------------------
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
    if (pickedTime == null) return;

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

  // -------------------------
  // Section selector (same UX pattern as UploadActivity)
  // -------------------------
  Widget _buildSectionChips() {
    return Wrap(
      spacing: 12,
      children:
          handledSections.map((section) {
            final isSelected = selectedSections.contains(section);
            return ChoiceChip(
              label: Text(section),
              selected: isSelected,
              selectedColor: const Color(0xFF1E40AF),
              labelStyle: TextStyle(
                color: isSelected ? Colors.white : Colors.black87,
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
    );
  }

  Future<void> _openSectionPickerDialog() async {
    // fallback to the same dialog style used previously
    final snapshot =
        await FirebaseFirestore.instance.collection('Sections').get();
    final all = snapshot.docs.map((d) => d.id).toList();
    final temp = List<String>.from(selectedSections);

    await showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text("Select Sections"),
            content: SizedBox(
              height: 320,
              width: 300,
              child: ListView(
                children:
                    all
                        .map(
                          (s) => CheckboxListTile(
                            title: Text(s),
                            value: temp.contains(s),
                            onChanged: (v) {
                              if (v == true)
                                temp.add(s);
                              else
                                temp.remove(s);
                              setState(() {});
                            },
                          ),
                        )
                        .toList(),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("Cancel"),
              ),
              ElevatedButton(
                onPressed: () {
                  setState(() => selectedSections = temp);
                  Navigator.pop(context);
                },
                child: const Text("Save"),
              ),
            ],
          ),
    );
  }

  // -------------------------
  // Question builder dialog (add / edit)
  // Supports: MCQ (configurable number of choices), T/F, Identification
  // -------------------------
  Future<void> _showQuestionDialog({QuizQuestion? existing, int? index}) async {
    final qCtrl = TextEditingController(text: existing?.question ?? '');
    final answerCtrl = TextEditingController(
      text: existing?.correctAnswer ?? '',
    );
    final altCtrl = TextEditingController(
      text: (existing?.altAnswers ?? []).join(', '),
    );
    String qType =
        existing != null
            ? (existing.choices.isEmpty
                ? 'identification'
                : (existing.choices.length == 2 &&
                        existing.choices.contains('True') &&
                        existing.choices.contains('False')
                    ? 'tf'
                    : 'mcq'))
            : 'mcq';
    int choiceCount = existing?.choices.length ?? 4;
    List<TextEditingController> choiceCtrls = List.generate(choiceCount, (i) {
      final text =
          (existing?.choices.length ?? 0) > i ? existing!.choices[i] : '';
      return TextEditingController(text: text);
    });

    // Ensure at least 2 choices for MCQ
    if (choiceCtrls.length < 2) {
      choiceCtrls = List.generate(4, (_) => TextEditingController());
      choiceCount = 4;
    }

    await showDialog(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder: (context, setStateDialog) {
              void ensureControllers(int n) {
                if (choiceCtrls.length < n) {
                  choiceCtrls.addAll(
                    List.generate(
                      n - choiceCtrls.length,
                      (_) => TextEditingController(),
                    ),
                  );
                } else if (choiceCtrls.length > n) {
                  choiceCtrls = choiceCtrls.sublist(0, n);
                }
              }

              return AlertDialog(
                title: Text(
                  existing == null ? 'Add Question' : 'Edit Question',
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Type selector
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: qType,
                              items: const [
                                DropdownMenuItem(
                                  value: 'mcq',
                                  child: Text('Multiple Choice'),
                                ),
                                DropdownMenuItem(
                                  value: 'tf',
                                  child: Text('True / False'),
                                ),
                                DropdownMenuItem(
                                  value: 'identification',
                                  child: Text('Identification'),
                                ),
                              ],
                              onChanged: (v) {
                                setStateDialog(() {
                                  qType = v ?? 'mcq';
                                  if (qType == 'tf') {
                                    choiceCtrls = [
                                      TextEditingController(text: 'True'),
                                      TextEditingController(text: 'False'),
                                    ];
                                    choiceCount = 2;
                                  } else if (qType == 'identification') {
                                    choiceCtrls = [];
                                    choiceCount = 0;
                                  } else {
                                    // ensure at least 4 choices
                                    choiceCount =
                                        choiceCount < 2 ? 4 : choiceCount;
                                    ensureControllers(choiceCount);
                                  }
                                });
                              },
                              decoration: const InputDecoration(
                                labelText: 'Question Type',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Question text
                      TextField(
                        controller: qCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Question',
                        ),
                      ),

                      const SizedBox(height: 8),

                      // MCQ choices UI
                      if (qType == 'mcq') ...[
                        Row(
                          children: [
                            const Text('Choices'),
                            const SizedBox(width: 12),
                            IconButton(
                              icon: const Icon(Icons.add),
                              onPressed: () {
                                setStateDialog(() {
                                  choiceCtrls.add(TextEditingController());
                                  choiceCount = choiceCtrls.length;
                                });
                              },
                            ),
                            if (choiceCtrls.length > 2)
                              IconButton(
                                icon: const Icon(Icons.remove),
                                onPressed: () {
                                  setStateDialog(() {
                                    choiceCtrls.removeLast();
                                    choiceCount = choiceCtrls.length;
                                  });
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ...choiceCtrls.asMap().entries.map((e) {
                          final idx = e.key;
                          final ctrl = e.value;
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: TextField(
                              controller: ctrl,
                              decoration: InputDecoration(
                                labelText: 'Choice ${idx + 1}',
                              ),
                            ),
                          );
                        }).toList(),
                        const SizedBox(height: 6),
                        TextField(
                          controller: answerCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Correct Answer (must match one choice)',
                          ),
                        ),
                      ],

                      // True/False — show a note and correct answer input
                      if (qType == 'tf') ...[
                        const SizedBox(height: 8),
                        const Text('True/False choices are: True, False'),
                        const SizedBox(height: 8),
                        TextField(
                          controller: answerCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Correct Answer (True or False)',
                          ),
                        ),
                      ],

                      // Identification
                      if (qType == 'identification') ...[
                        const SizedBox(height: 8),
                        TextField(
                          controller: answerCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Correct Answer (case-insensitive)',
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: altCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Alternate answers (comma-separated)',
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      final qText = qCtrl.text.trim();
                      if (qText.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Question text is required'),
                          ),
                        );
                        return;
                      }

                      // Build the QuizQuestion
                      final id = existing?.id ?? _uuid.v4();
                      final type = qType;
                      final correct = answerCtrl.text.trim();
                      final alts =
                          altCtrl.text
                              .split(',')
                              .map((s) => s.trim())
                              .where((s) => s.isNotEmpty)
                              .toList();

                      if (type == 'identification') {
                        final q = QuizQuestion(
                          id: id,
                          question: qText,
                          choices: [],
                          correctAnswer: correct,
                          altAnswers: alts,
                        );
                        setState(() {
                          if (existing != null && index != null)
                            questions[index] = q;
                          else
                            questions.add(q);
                        });
                        Navigator.pop(context);
                        return;
                      }

                      // tf
                      if (type == 'tf') {
                        final choices = ['True', 'False'];
                        final q = QuizQuestion(
                          id: id,
                          question: qText,
                          choices: choices,
                          correctAnswer: correct,
                          altAnswers: [],
                        );
                        setState(() {
                          if (existing != null && index != null)
                            questions[index] = q;
                          else
                            questions.add(q);
                        });
                        Navigator.pop(context);
                        return;
                      }

                      // mcq
                      final filledChoices =
                          choiceCtrls
                              .map((c) => c.text.trim())
                              .where((s) => s.isNotEmpty)
                              .toList();
                      if (filledChoices.length < 2) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('At least 2 choices required'),
                          ),
                        );
                        return;
                      }
                      final corr = correct;
                      if (!filledChoices.contains(corr)) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Correct answer must match one of the choices',
                            ),
                          ),
                        );
                        return;
                      }

                      final q = QuizQuestion(
                        id: id,
                        question: qText,
                        choices: filledChoices,
                        correctAnswer: corr,
                        altAnswers: [],
                      );
                      setState(() {
                        if (existing != null && index != null)
                          questions[index] = q;
                        else
                          questions.add(q);
                      });
                      Navigator.pop(context);
                    },
                    child: Text(existing == null ? 'Add' : 'Save'),
                  ),
                ],
              );
            },
          ),
    );
  }

  // Remove a question
  void _removeQuestionAt(int idx) {
    setState(() => questions.removeAt(idx));
  }

  // Edit a question
  void _editQuestionAt(int idx) {
    final q = questions[idx];
    _showQuestionDialog(existing: q, index: idx);
  }

  // -------------------------
  // Save quiz (mirrors UploadActivity)
  // -------------------------
  Future<void> _saveQuiz() async {
    if (titleController.text.isEmpty ||
        selectedSections.isEmpty ||
        questions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Please fill Title, Sections and add at least one question.",
          ),
        ),
      );
      return;
    }

    // maxScore auto if empty
    if (maxScoreController.text.trim().isEmpty) {
      maxScoreController.text = questions.length.toString();
    }

    // Ensure maxScore is numeric
    final maxScore =
        int.tryParse(maxScoreController.text.trim()) ?? questions.length;

    // time limit optional
    final timeLimit =
        int.tryParse(timeLimitController.text.trim() ?? '') ?? null;

    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (_) => AlertDialog(
            title: Text(widget.editMode ? 'Confirm Update' : 'Confirm Upload'),
            content: Text(
              widget.editMode
                  ? 'Update this quiz with new information?'
                  : 'Upload this generated quiz?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(widget.editMode ? 'Update' : 'Upload'),
              ),
            ],
          ),
    );

    if (confirm != true) return;

    setState(() => isSaving = true);

    try {
      final quizId =
          widget.activityId ??
          FirebaseFirestore.instance.collection('x').doc().id;

      final activityData = {
        'title': titleController.text.trim(),
        'description': instructionsController.text.trim(),
        'uploadDate': FieldValue.serverTimestamp(),
        'allowed_sections': selectedSections,
        'subjectId': subjectId,
        'teacherName': teacherName,
        // store deadline as Timestamp like UploadActivity
        'deadline':
            selectedDeadline != null
                ? Timestamp.fromDate(selectedDeadline!)
                : null,
        'maxScore': maxScore,
        'type': 'quiz',
        // store questions verbatim
        'questions': questions.map((q) => q.toMap()).toList(),
        // timeLimit in minutes (nullable)
        if (timeLimit != null) 'timeLimit': timeLimit,
      };

      final teacherRef = FirebaseFirestore.instance
          .collection('Teachers')
          .doc(employeeId)
          .collection('activities')
          .doc(quizId);

      // Write teacher copy (merge to allow edit/update)
      await teacherRef.set(activityData, SetOptions(merge: true));

      // When editing, handle removed sections (delete old copies)
      if (widget.editMode && widget.existingData != null) {
        final oldSections = List<String>.from(
          widget.existingData?['allowed_sections'] ?? [],
        );
        final removed =
            oldSections.where((s) => !selectedSections.contains(s)).toList();
        for (final section in removed) {
          await FirebaseFirestore.instance
              .collection('Sections')
              .doc(section)
              .collection('subjects')
              .doc(subjectId)
              .collection('Activities')
              .doc(quizId)
              .delete()
              .catchError((_) {});
        }
      }

      // Prepare section activity data (exclude allowed_sections as UploadActivity did)
      final sectionActivityData = Map<String, dynamic>.from(activityData)
        ..remove('allowed_sections');

      // Write to selected sections and pre-create empty submissions from roster
      for (final section in selectedSections) {
        final sectionActRef = FirebaseFirestore.instance
            .collection('Sections')
            .doc(section)
            .collection('subjects')
            .doc(subjectId)
            .collection('Activities')
            .doc(quizId);
        await sectionActRef.set(sectionActivityData);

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
            "locked": true,
            "lrn": lrn,
          }, SetOptions(merge: true));
        }
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.editMode
                ? 'Quiz updated successfully.'
                : 'Quiz uploaded successfully.',
          ),
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint("Error saving quiz: $e");
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Operation failed: $e")));
    } finally {
      setState(() => isSaving = false);
    }
  }

  // -------------------------
  // UI Build
  // -------------------------
  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;

    return teacher_custom_scaffold(
      title: widget.editMode ? "Edit Quiz" : "Create Quiz",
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
                          label: "Quiz Title",
                          icon: Icons.title,
                        ),
                        const SizedBox(height: 16),
                        _buildTextField(
                          controller: instructionsController,
                          label: "Instructions (optional)",
                          icon: Icons.description,
                          maxLines: 3,
                        ),
                        const SizedBox(height: 16),

                        // Max score & time limit
                        Row(
                          children: [
                            Expanded(
                              child: _buildTextField(
                                controller: maxScoreController,
                                label: "Max Score (auto = #questions)",
                                icon: Icons.score,
                                keyboardType: TextInputType.number,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildTextField(
                                controller: timeLimitController,
                                label: "Time limit (minutes, optional)",
                                icon: Icons.timer,
                                keyboardType: TextInputType.number,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Deadline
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
                        const SizedBox(height: 16),

                        // Sections
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              "Select Sections",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            TextButton(
                              onPressed:
                                  () => setState(
                                    () =>
                                        selectedSections = [...handledSections],
                                  ),
                              child: const Text("Add All"),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _buildSectionChips(),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _openSectionPickerDialog,
                            child: const Text("Open section selector"),
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Questions list
                        const Text(
                          "Questions",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (questions.isEmpty)
                          const Center(
                            child: Text(
                              "No questions yet. Add questions below.",
                              style: TextStyle(color: Colors.black54),
                            ),
                          ),
                        ...questions.asMap().entries.map((e) {
                          final idx = e.key;
                          final q = e.value;
                          return Card(
                            elevation: 2,
                            margin: const EdgeInsets.symmetric(vertical: 8),
                            child: ListTile(
                              title: Text("${idx + 1}. ${q.question}"),
                              subtitle:
                                  q.choices.isEmpty
                                      ? Text(
                                        "Identification — Answer: ${q.correctAnswer}",
                                      )
                                      : Text(
                                        "Type: ${q.choices.length == 2 && q.choices.contains('True') && q.choices.contains('False') ? 'True/False' : 'MCQ'}",
                                      ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(
                                      Icons.edit,
                                      color: Colors.blueAccent,
                                    ),
                                    onPressed: () => _editQuestionAt(idx),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.delete,
                                      color: Colors.redAccent,
                                    ),
                                    onPressed: () => _removeQuestionAt(idx),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                        const SizedBox(height: 8),
                        ElevatedButton.icon(
                          onPressed: () => _showQuestionDialog(),
                          icon: const Icon(Icons.add),
                          label: const Text("Add Question"),
                        ),
                        const SizedBox(height: 32),

                        Center(
                          child: ElevatedButton(
                            onPressed: isSaving ? null : _saveQuiz,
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
                            child:
                                isSaving
                                    ? const CircularProgressIndicator(
                                      color: Colors.white,
                                    )
                                    : Text(
                                      widget.editMode
                                          ? "Update Quiz"
                                          : "Upload Quiz",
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
