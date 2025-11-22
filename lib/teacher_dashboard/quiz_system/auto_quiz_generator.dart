import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:html_unescape/html_unescape.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import 'package:kis_performance_tracker/components/components_barrel.dart';
import '../quiz_system/quiz_models.dart';
import '../quiz_system/quiz_repository.dart';

class AutoQuizGeneratorPage extends StatefulWidget {
  const AutoQuizGeneratorPage({super.key});

  @override
  State<AutoQuizGeneratorPage> createState() => _AutoQuizGeneratorPageState();
}

class _AutoQuizGeneratorPageState extends State<AutoQuizGeneratorPage> {
  final _titleCtrl = TextEditingController(text: "Auto-generated Quiz");
  final _instructionsCtrl = TextEditingController(
    text: "Answer the following questions.",
  );
  bool loadingCategories = true;
  bool generating = false;
  List<Map<String, dynamic>> categories = []; // {id, name}
  int? selectedCategoryId;
  String selectedDifficulty = 'medium';
  String selectedType = 'multiple'; // 'multiple' or 'boolean'
  int amount = 10;

  String? teacherId;
  String? subjectId;

  List<QuizQuestion> generatedQuestions = [];

  DateTime? selectedDeadline;
  List<String> selectedSections = [];

  final _unescape = HtmlUnescape();

  @override
  void initState() {
    super.initState();
    _loadTeacherInfo();
    _fetchCategories();
  }

  Future<void> _loadTeacherInfo() async {
    final prefs = await SharedPreferences.getInstance();
    teacherId = prefs.getString('employeeId');
    subjectId = prefs.getString('teacherSubjectId');
    setState(() {});
  }

  Future<void> _fetchCategories() async {
    setState(() => loadingCategories = true);
    try {
      final res = await http.get(
        Uri.parse('https://opentdb.com/api_category.php'),
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final List list = data['trivia_categories'] ?? [];
        categories =
            list
                .map<Map<String, dynamic>>(
                  (c) => {'id': c['id'] as int, 'name': c['name'] as String},
                )
                .toList();
      }
    } catch (e) {
      // ignore - UI will present fallback
    } finally {
      setState(() => loadingCategories = false);
    }
  }

  Future<void> _pickSections() async {
    final snap = await FirebaseFirestore.instance.collection('Sections').get();
    final all = snap.docs.map((d) => d.id).toList();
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
                              if (v == true) {
                                temp.add(s);
                              } else {
                                temp.remove(s);
                              }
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

  Future<void> _pickDeadline() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (time == null) return;
    setState(() {
      selectedDeadline = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _generateFromOpenTrivia() async {
    if (amount <= 0 || amount > 50) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Choose amount between 1 and 50.")),
      );
      return;
    }
    setState(() => generating = true);
    try {
      final params = <String, String>{
        'amount': amount.toString(),
        if (selectedCategoryId != null)
          'category': selectedCategoryId.toString(),
        if (selectedDifficulty.isNotEmpty) 'difficulty': selectedDifficulty,
        if (selectedType.isNotEmpty) 'type': selectedType,
      };
      final uri = Uri.https('opentdb.com', '/api.php', params);
      final res = await http.get(uri);
      if (res.statusCode != 200) throw Exception('API error ${res.statusCode}');
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      final code = body['response_code'] as int? ?? 1;
      if (code != 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("OpenTrivia returned no results.")),
        );
        setState(() => generating = false);
        return;
      }
      final List results = body['results'] ?? [];
      final List<QuizQuestion> qs = [];

      for (final item in results) {
        final type = (item['type'] ?? '').toString();
        final questionText = _unescape.convert(item['question'] ?? '');
        final correct = _unescape.convert(item['correct_answer'] ?? '');
        final incorrect =
            (item['incorrect_answers'] as List? ?? [])
                .map((e) => _unescape.convert(e ?? ''))
                .toList();

        // Build choices list for multiple type
        List<String> choices = [];
        if (type == 'multiple') {
          choices = List<String>.from(incorrect)..add(correct);
          choices.shuffle();
        } else if (type == 'boolean') {
          choices = ['True', 'False'];
        }

        // create uuid for id
        final id = const Uuid().v4();

        qs.add(
          QuizQuestion(
            id: id,
            question: questionText,
            choices: choices,
            correctAnswer: correct,
            altAnswers: [], // no alt answers from API
          ),
        );
      }

      setState(() {
        generatedQuestions = qs;
      });
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Failed to generate: $e")));
    } finally {
      setState(() => generating = false);
    }
  }

  Future<void> _saveGeneratedQuiz() async {
    if (teacherId == null || teacherId!.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Teacher ID not found.")));
      return;
    }
    if (subjectId == null || subjectId!.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Subject ID not found.")));
      return;
    }
    if (generatedQuestions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("No generated questions to save.")),
      );
      return;
    }
    if (selectedSections.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Select at least one section.")),
      );
      return;
    }

    setState(() => generating = true);
    try {
      final repo = QuizRepository();
      await repo.createQuiz(
        teacherId: teacherId!,
        sectionId: selectedSections.first,
        subjectId: subjectId!,
        title: _titleCtrl.text.trim(),
        instructions: _instructionsCtrl.text.trim(),
        deadline: selectedDeadline,
        allowedSections: selectedSections,
        questions: generatedQuestions,
      );

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Quiz saved successfully.")));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Failed to save quiz: $e")));
    } finally {
      setState(() => generating = false);
    }
  }

  Widget _previewQuestionTile(QuizQuestion q, int idx) {
    return Card(
      elevation: 1,
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: ListTile(
        title: Text("${idx + 1}. ${q.question}"),
        subtitle:
            q.choices.isEmpty
                ? Text("Answer: ${q.correctAnswer}")
                : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 6),
                    ...q.choices.map((c) => Text("• $c")),
                    const SizedBox(height: 6),
                    Text(
                      "Correct: ${q.correctAnswer}",
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
        trailing: PopupMenuButton<String>(
          onSelected: (v) {
            if (v == 'remove') {
              setState(
                () => generatedQuestions.removeWhere((x) => x.id == q.id),
              );
            }
          },
          itemBuilder:
              (_) => [
                const PopupMenuItem(value: 'remove', child: Text('Remove')),
              ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _instructionsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return teacher_custom_scaffold(
      title: "Generate Quiz (OpenTrivia)",
      bodyContent: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(labelText: "Quiz Title"),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _instructionsCtrl,
              decoration: const InputDecoration(labelText: "Instructions"),
              maxLines: 3,
            ),
            const SizedBox(height: 12),

            // Options: amount, category, difficulty, type
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: amount.toString(),
                    decoration: const InputDecoration(labelText: "Amount"),
                    keyboardType: TextInputType.number,
                    onChanged: (v) {
                      final n = int.tryParse(v) ?? amount;
                      setState(() => amount = n);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: selectedDifficulty,
                    items:
                        ['easy', 'medium', 'hard']
                            .map(
                              (d) => DropdownMenuItem(
                                value: d,
                                child: Text(d.capitalize()),
                              ),
                            )
                            .toList(),
                    onChanged:
                        (v) =>
                            setState(() => selectedDifficulty = v ?? 'medium'),
                    decoration: const InputDecoration(labelText: "Difficulty"),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: selectedType,
                    items: [
                      const DropdownMenuItem(
                        value: 'multiple',
                        child: Text('Multiple'),
                      ),
                      const DropdownMenuItem(
                        value: 'boolean',
                        child: Text('True/False'),
                      ),
                    ],
                    onChanged:
                        (v) => setState(() => selectedType = v ?? 'multiple'),
                    decoration: const InputDecoration(labelText: "Type"),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Category dropdown
            loadingCategories
                ? const LinearProgressIndicator()
                : DropdownButtonFormField<int?>(
                  value: selectedCategoryId,
                  items:
                      [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text("Any Category"),
                        ),
                      ] +
                      categories
                          .map(
                            (c) => DropdownMenuItem(
                              value: c['id'] as int,
                              child: Text(c['name'] as String),
                            ),
                          )
                          .toList(),
                  onChanged: (v) => setState(() => selectedCategoryId = v),
                  decoration: const InputDecoration(labelText: "Category"),
                ),

            const SizedBox(height: 16),

            // Generate button
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: generating ? null : _generateFromOpenTrivia,
                    icon: const Icon(Icons.auto_fix_high),
                    label:
                        generating
                            ? const Text("Generating...")
                            : const Text("Generate"),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),
            // Sections & deadline
            Row(
              children: [
                ElevatedButton(
                  onPressed: _pickSections,
                  child: const Text("Select Sections"),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _pickDeadline,
                  child: const Text("Set Deadline"),
                ),
                const SizedBox(width: 8),
                if (selectedDeadline != null)
                  Text(
                    DateFormat(
                      'MMM dd, yyyy – hh:mm a',
                    ).format(selectedDeadline!),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children:
                  selectedSections.map((s) => Chip(label: Text(s))).toList(),
            ),

            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 8),
            const Text(
              "Preview",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),

            if (generatedQuestions.isEmpty)
              const Text("No generated questions yet."),
            ...generatedQuestions
                .asMap()
                .entries
                .map((e) => _previewQuestionTile(e.value, e.key))
                .toList(),

            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: generating ? null : _saveGeneratedQuiz,
              icon: const Icon(Icons.save),
              label: const Text("Save Generated Quiz"),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}

/// Simple extension to capitalize strings for the dropdown labels
extension _CapExt on String {
  String capitalize() {
    if (isEmpty) return this;
    return this[0].toUpperCase() + substring(1);
  }
}
