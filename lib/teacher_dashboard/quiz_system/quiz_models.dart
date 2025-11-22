import 'package:cloud_firestore/cloud_firestore.dart';

/// --------------------------------------
/// QUIZ QUESTION MODEL
/// --------------------------------------
class QuizQuestion {
  final String id;
  final String question;
  final List<String> choices; // empty list = identification type
  final String correctAnswer;
  final List<String> altAnswers;

  QuizQuestion({
    required this.id,
    required this.question,
    required this.choices,
    required this.correctAnswer,
    required this.altAnswers,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'question': question,
      'choices': choices,
      'correctAnswer': correctAnswer,
      'altAnswers': altAnswers,
    };
  }

  factory QuizQuestion.fromMap(Map<String, dynamic> map) {
    return QuizQuestion(
      id: map['id'] ?? '',
      question: map['question'] ?? '',
      choices: List<String>.from(map['choices'] ?? []),
      correctAnswer: map['correctAnswer'] ?? '',
      altAnswers: List<String>.from(map['altAnswers'] ?? []),
    );
  }
}

/// --------------------------------------
/// QUIZ ACTIVITY MODEL
/// Stored inside:
/// Sections/{sectionId}/subjects/{subjectId}/Activities/{activityId}
/// --------------------------------------
class QuizActivityModel {
  final String id;
  final String title;
  final String instructions;
  final DateTime? deadline;
  final DateTime uploadDate;
  final List<String> allowedSections;
  final List<QuizQuestion> questions;
  final double maxScore;

  QuizActivityModel({
    required this.id,
    required this.title,
    required this.instructions,
    required this.deadline,
    required this.uploadDate,
    required this.allowedSections,
    required this.questions,
    required this.maxScore,
  });

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'instructions': instructions,
      'deadline': deadline,
      'uploadDate': uploadDate,
      'allowed_sections': allowedSections,
      'type': 'quiz',
      'maxScore': maxScore,
      'questions': questions.map((q) => q.toMap()).toList(),
    };
  }

  factory QuizActivityModel.fromDoc(String id, Map<String, dynamic> map) {
    final qs =
        (map['questions'] ?? [])
            .map<QuizQuestion>(
              (q) => QuizQuestion.fromMap(Map<String, dynamic>.from(q)),
            )
            .toList();

    return QuizActivityModel(
      id: id,
      title: map['title'] ?? '',
      instructions: map['instructions'] ?? map['description'] ?? '',
      deadline:
          map['deadline'] != null
              ? (map['deadline'] as Timestamp).toDate()
              : null,
      uploadDate:
          map['uploadDate'] != null
              ? (map['uploadDate'] as Timestamp).toDate()
              : DateTime.now(),
      allowedSections: List<String>.from(map['allowed_sections'] ?? []),
      questions: qs,
      maxScore: (map['maxScore'] ?? map['totalScore'] ?? qs.length).toDouble(),
    );
  }
}

/// --------------------------------------
/// STUDENT SUBMISSION MODEL
/// Stored inside:
/// Sections/{sectionId}/subjects/{subjectId}/Activities/{activityId}/Submissions/{LRN}
/// --------------------------------------
class QuizSubmissionModel {
  final String lrn;
  final String studentName;
  final bool locked;
  final double score;
  final DateTime submittedAt;
  final Map<String, dynamic> answers;

  QuizSubmissionModel({
    required this.lrn,
    required this.studentName,
    required this.locked,
    required this.score,
    required this.submittedAt,
    required this.answers,
  });

  Map<String, dynamic> toMap() {
    return {
      'lrn': lrn,
      'studentName': studentName,
      'locked': locked,
      'score': score,
      'submittedAt': submittedAt,
      'answers': answers,
    };
  }
}
