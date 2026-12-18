/// One multiple-choice question of a Mode 2 quiz (FR5).
///
/// Five questions are created by the teacher in the app and stored inside
/// the attendance session document in Firestore.
class QuizQuestionModel {
  final String question;
  final List<String> options;
  final int correctIndex;

  const QuizQuestionModel({
    required this.question,
    required this.options,
    required this.correctIndex,
  });

  bool get isValid =>
      question.trim().isNotEmpty &&
      options.length >= 2 &&
      options.every((option) => option.trim().isNotEmpty) &&
      correctIndex >= 0 &&
      correctIndex < options.length;

  factory QuizQuestionModel.fromMap(Map<String, dynamic> map) {
    return QuizQuestionModel(
      question: (map['question'] ?? '') as String,
      options: ((map['options'] as List?) ?? const [])
          .map((option) => option.toString())
          .toList(),
      correctIndex: (map['correctIndex'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'question': question,
      'options': options,
      'correctIndex': correctIndex,
    };
  }
}
