import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/attendance_logic.dart';
import '../../data/models/quiz_question_model.dart';
import 'countdown_ring_widget.dart';
import 'session_banner_widget.dart';

/// Mode 2 quiz UI (FR5): five multiple-choice questions, a visible
/// countdown, and a submit button that stays disabled until every
/// question is answered. Kept separate from Firestore so it can be
/// widget-tested directly (P7).
class QuizView extends StatefulWidget {
  final List<QuizQuestionModel> questions;
  final DateTime expiryTime;
  final int totalSeconds;
  final bool isSubmitting;
  final void Function(List<int?> answers) onSubmit;

  const QuizView({
    super.key,
    required this.questions,
    required this.expiryTime,
    this.totalSeconds = 120,
    required this.onSubmit,
    this.isSubmitting = false,
  });

  @override
  State<QuizView> createState() => _QuizViewState();
}

class _QuizViewState extends State<QuizView> {
  late final List<int?> _answers;
  bool _expired = false;

  @override
  void initState() {
    super.initState();
    _answers = List<int?>.filled(widget.questions.length, null);
    _expired = isSessionExpired(DateTime.now(), widget.expiryTime);
  }

  bool get _canSubmit =>
      !_expired &&
      !widget.isSubmitting &&
      allQuestionsAnswered(_answers, widget.questions.length);

  @override
  Widget build(BuildContext context) {
    final answeredCount = _answers.where((a) => a != null).length;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: SessionBannerWidget(
            isActive: !_expired,
            activeText: 'Quiz Active — answer all 5 questions',
          ),
        ),
        const SizedBox(height: 12),
        CountdownRingWidget(
          expiryTime: widget.expiryTime,
          totalSeconds: widget.totalSeconds,
          onExpire: () {
            if (mounted) setState(() => _expired = true);
          },
        ),
        const SizedBox(height: 8),
        Text(
          'Answered $answeredCount of ${widget.questions.length}',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: widget.questions.length,
            itemBuilder: (context, questionIndex) {
              final question = widget.questions[questionIndex];
              return Card(
                margin: const EdgeInsets.only(bottom: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Q${questionIndex + 1}. ${question.question}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (
                        var optionIndex = 0;
                        optionIndex < question.options.length;
                        optionIndex++
                      )
                        _buildOption(
                          questionIndex,
                          optionIndex,
                          question.options[optionIndex],
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                key: const Key('quizSubmitButton'),
                // Disabled until all five questions are answered (FR5).
                onPressed: _canSubmit
                    ? () => widget.onSubmit(List<int?>.of(_answers))
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  disabledBackgroundColor: AppColors.border,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: widget.isSubmitting
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 3,
                        ),
                      )
                    : Text(
                        _expired
                            ? 'Session Expired'
                            : 'Submit Quiz ($answeredCount/${widget.questions.length} answered)',
                        style: const TextStyle(
                          fontSize: 17,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOption(int questionIndex, int optionIndex, String text) {
    final selected = _answers[questionIndex] == optionIndex;
    // Implicit animation (P5): the option colour animates on selection.
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.12)
              : AppColors.background,
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: ListTile(
          dense: true,
          leading: Icon(
            selected
                ? Icons.radio_button_checked
                : Icons.radio_button_unchecked,
            color: selected ? AppColors.primary : AppColors.textSecondary,
          ),
          title: Text(text),
          onTap: _expired
              ? null
              : () => setState(() => _answers[questionIndex] = optionIndex),
        ),
      ),
    );
  }
}
