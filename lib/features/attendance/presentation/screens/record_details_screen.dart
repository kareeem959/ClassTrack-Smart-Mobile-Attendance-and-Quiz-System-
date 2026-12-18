import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/attendance_record_model.dart';
import '../../data/models/attendance_session_model.dart';

/// Details behind a Present/Rejected row on the teacher dashboard.
///
/// Mode 2: the student's score and, per question, the answer they
/// chose vs the correct answer. Mode 1: punch-in time, distance vs
/// the allowed radius, and the recorded location.
class RecordDetailsScreen extends StatelessWidget {
  final AttendanceRecordModel record;
  final AttendanceSessionModel? session;

  const RecordDetailsScreen({
    super.key,
    required this.record,
    required this.session,
  });

  @override
  Widget build(BuildContext context) {
    final isQuiz = session?.isQuiz ?? record.quizScore != null;
    final color = record.isPresent ? AppColors.secondary : AppColors.error;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Attendance Details',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: color.withValues(alpha: 0.12),
                        child: Icon(
                          record.isPresent ? Icons.check : Icons.close,
                          color: color,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              record.studentName.isEmpty
                                  ? 'Unknown student'
                                  : record.studentName,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (record.studentCode.isNotEmpty)
                              Text(
                                'Code: ${record.studentCode}',
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          record.isPresent ? 'Present' : 'Rejected',
                          style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _row(
                    Icons.access_time,
                    isQuiz ? 'Submitted At' : 'Punch-In Time',
                    DateFormat('dd/MM/yyyy hh:mm a').format(record.timestamp),
                  ),
                  _row(
                    Icons.radar,
                    'Distance from Teacher',
                    '${record.distance.toStringAsFixed(1)} m'
                        '${session == null ? '' : ' (allowed ${session!.radius.toInt()} m)'}',
                  ),
                  _row(
                    Icons.location_on_outlined,
                    'Recorded Location',
                    '${record.latitude.toStringAsFixed(6)}, '
                        '${record.longitude.toStringAsFixed(6)}',
                  ),
                  if (isQuiz)
                    _row(
                      Icons.quiz_outlined,
                      'Quiz Score',
                      '${record.quizScore ?? 0}/5',
                    ),
                ],
              ),
            ),
          ),
          if (isQuiz) ...[
            const SizedBox(height: 16),
            const Text(
              'Answers',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            if (session == null || session!.quizQuestions.isEmpty)
              const Text(
                'The quiz questions for this session are not available.',
                style: TextStyle(color: AppColors.textSecondary),
              )
            else if (record.quizAnswers.isEmpty)
              const Text(
                'Answers were not stored for this record '
                '(it was saved before answer review was added). '
                'The score above is still correct.',
                style: TextStyle(color: AppColors.textSecondary),
              )
            else
              for (var i = 0; i < session!.quizQuestions.length; i++)
                _questionCard(i),
          ],
        ],
      ),
    );
  }

  Widget _questionCard(int index) {
    final question = session!.quizQuestions[index];
    final chosen = index < record.quizAnswers.length
        ? record.quizAnswers[index]
        : -1;
    final isCorrect = chosen == question.correctIndex;
    String optionText(int optionIndex) =>
        optionIndex >= 0 && optionIndex < question.options.length
        ? question.options[optionIndex]
        : 'No answer';
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  isCorrect ? Icons.check_circle : Icons.cancel,
                  color: isCorrect ? AppColors.secondary : AppColors.error,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Q${index + 1}. ${question.question}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Student answer: ${optionText(chosen)}',
              style: TextStyle(
                color: isCorrect ? AppColors.secondary : AppColors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (!isCorrect) ...[
              const SizedBox(height: 6),
              Text(
                'Correct answer: ${optionText(question.correctIndex)}',
                style: const TextStyle(
                  color: AppColors.secondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _row(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, color: AppColors.textSecondary, size: 20),
          const SizedBox(width: 12),
          Text(label, style: const TextStyle(color: AppColors.textSecondary)),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
