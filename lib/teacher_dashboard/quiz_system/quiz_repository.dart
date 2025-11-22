import 'package:cloud_firestore/cloud_firestore.dart';
import 'quiz_models.dart';

class QuizRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// ----------------------------------------------------------
  /// Path helper:
  /// Sections/{sectionId}/subjects/{subjectId}/Activities/{activityId}
  /// ----------------------------------------------------------
  DocumentReference activityDoc(
    String sectionId,
    String subjectId,
    String activityId,
  ) {
    return _db
        .collection('Sections')
        .doc(sectionId)
        .collection('subjects')
        .doc(subjectId)
        .collection('Activities')
        .doc(activityId);
  }

  /// ----------------------------------------------------------
  /// TEACHER: CREATE A QUIZ
  /// Creates:
  /// 1) Teacher copy:  Teachers/{teacherId}/activities/{activityId}
  /// 2) Copies to all allowed Sections/{section}/subjects/{subjectId}/Activities/{activityId}
  /// ----------------------------------------------------------
  Future<String> createQuiz({
    required String teacherId,
    required String sectionId, // not used, but required for API consistency
    required String subjectId,
    required String title,
    required String instructions,
    required DateTime? deadline,
    required List<String> allowedSections,
    required List<QuizQuestion> questions,
  }) async {
    final teacherActivityRef =
        _db
            .collection('Teachers')
            .doc(teacherId)
            .collection('activities')
            .doc();

    final quizData = {
      'title': title,
      'description': instructions,
      'deadline': deadline,
      'uploadDate': FieldValue.serverTimestamp(),
      'allowed_sections': allowedSections,
      'type': 'quiz',
      'questions': questions.map((q) => q.toMap()).toList(),
      'subjectId': subjectId,
      'maxScore': questions.length.toDouble(),
    };

    // 1) Write to teacher copy
    await teacherActivityRef.set(quizData);

    // 2) Copy to all allowed sections
    for (final sec in allowedSections) {
      await _db
          .collection('Sections')
          .doc(sec)
          .collection('subjects')
          .doc(subjectId)
          .collection('Activities')
          .doc(teacherActivityRef.id)
          .set(quizData);
    }

    return teacherActivityRef.id;
  }

  /// ----------------------------------------------------------
  /// GET QUIZ (STUDENT VERSION)
  /// Removes answers to prevent cheating
  /// ----------------------------------------------------------
  Future<QuizActivityModel?> getQuizForStudent({
    required String sectionId,
    required String subjectId,
    required String activityId,
  }) async {
    final doc = await activityDoc(sectionId, subjectId, activityId).get();

    if (!doc.exists) return null;

    final data = doc.data() as Map<String, dynamic>;

    // Strip out correct answers + alternate answers
    final filteredQuestions =
        (data['questions'] ?? []).map((q) {
          final m = Map<String, dynamic>.from(q);
          m.remove('correctAnswer');
          m.remove('altAnswers');
          return m;
        }).toList();

    data['questions'] = filteredQuestions;

    return QuizActivityModel.fromDoc(doc.id, data);
  }

  /// ----------------------------------------------------------
  /// INTERNAL: compute student score
  /// ----------------------------------------------------------
  double computeScore(
    List<QuizQuestion> questions,
    Map<String, dynamic> answers,
  ) {
    int score = 0;

    for (final q in questions) {
      final studentAns = (answers[q.id] ?? '').toString().trim().toLowerCase();

      final correct = q.correctAnswer.trim().toLowerCase();

      if (studentAns == correct) {
        score++;
        continue;
      }

      // Check alternate answers
      if (q.altAnswers.any((alt) => alt.trim().toLowerCase() == studentAns)) {
        score++;
      }
    }

    return score.toDouble();
  }

  /// ----------------------------------------------------------
  /// STUDENT: SUBMIT QUIZ
  /// Submissions/{LRN}
  /// ----------------------------------------------------------
  Future<void> submitQuiz({
    required String lrn,
    required String studentName,
    required String sectionId,
    required String subjectId,
    required String activityId,
    required Map<String, dynamic> answers,
  }) async {
    final doc = await activityDoc(sectionId, subjectId, activityId).get();

    if (!doc.exists) throw Exception("Quiz does not exist.");

    final quiz = QuizActivityModel.fromDoc(
      doc.id,
      doc.data() as Map<String, dynamic>,
    );

    final score = computeScore(quiz.questions, answers);

    final submissionRef = activityDoc(
      sectionId,
      subjectId,
      activityId,
    ).collection("Submissions").doc(lrn);

    await submissionRef.set({
      'lrn': lrn,
      'studentName': studentName,
      'answers': answers,
      'score': score,
      'locked': true,
      'submittedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// ----------------------------------------------------------
  /// TEACHER: REOPEN QUIZ FOR A STUDENT
  /// Sets locked:false
  /// ----------------------------------------------------------
  Future<void> reopenSubmission({
    required String sectionId,
    required String subjectId,
    required String activityId,
    required String lrn,
  }) async {
    await activityDoc(
      sectionId,
      subjectId,
      activityId,
    ).collection("Submissions").doc(lrn).update({'locked': false});
  }

  /// ----------------------------------------------------------
  /// TEACHER: GET ALL SUBMISSIONS FOR A QUIZ
  /// ----------------------------------------------------------
  Future<List<QuizSubmissionModel>> getSubmissions({
    required String sectionId,
    required String subjectId,
    required String activityId,
  }) async {
    final snap =
        await activityDoc(sectionId, subjectId, activityId)
            .collection("Submissions")
            .orderBy("submittedAt", descending: true)
            .get();

    return snap.docs.map((doc) {
      final data = doc.data();

      return QuizSubmissionModel(
        lrn: data['lrn'] ?? '',
        studentName: data['studentName'] ?? '',
        locked: data['locked'] ?? true,
        score: (data['score'] ?? 0).toDouble(),
        submittedAt:
            data['submittedAt'] != null
                ? (data['submittedAt'] as Timestamp).toDate()
                : DateTime.now(),
        answers: Map<String, dynamic>.from(data['answers'] ?? {}),
      );
    }).toList();
  }
}
