import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/quiz_question_model.dart';

/// Teacher creates the five Mode 2 questions in the app (FR5).
/// Returns a `List<QuizQuestionModel>` through Navigator.pop.
class QuizEditorScreen extends StatefulWidget {
  final List<QuizQuestionModel> initialQuestions;

  const QuizEditorScreen({super.key, this.initialQuestions = const []});

  @override
  State<QuizEditorScreen> createState() => _QuizEditorScreenState();
}

class _QuizEditorScreenState extends State<QuizEditorScreen> {
  static const int _questionCount = 5;
  static const int _optionCount = 4;

  late final List<TextEditingController> _questionControllers;
  late final List<List<TextEditingController>> _optionControllers;
  late final List<int> _correctIndexes;

  @override
  void initState() {
    super.initState();
    _questionControllers = List.generate(
      _questionCount,
      (i) => TextEditingController(
        text: i < widget.initialQuestions.length
            ? widget.initialQuestions[i].question
            : '',
      ),
    );
    _optionControllers = List.generate(
      _questionCount,
      (i) => List.generate(
        _optionCount,
        (j) => TextEditingController(
          text:
              i < widget.initialQuestions.length &&
                  j < widget.initialQuestions[i].options.length
              ? widget.initialQuestions[i].options[j]
              : '',
        ),
      ),
    );
    _correctIndexes = List.generate(
      _questionCount,
      (i) => i < widget.initialQuestions.length
          ? widget.initialQuestions[i].correctIndex
          : 0,
    );
  }

  @override
  void dispose() {
    for (final controller in _questionControllers) {
      controller.dispose();
    }
    for (final row in _optionControllers) {
      for (final controller in row) {
        controller.dispose();
      }
    }
    super.dispose();
  }

  /// Demo helper so a session can be started quickly in class.
  void _fillSampleQuestions() {
    const samples = [
      (
        'Which widget rebuilds when a stream emits new data?',
        ['StreamBuilder', 'Scaffold', 'AppBar', 'Icon'],
        0,
      ),
      (
        'What does MVVM stand for?',
        [
          'Model View ViewModel',
          'Main View Virtual Machine',
          'Model Value View Map',
          'Mobile View ViewModel',
        ],
        0,
      ),
      (
        'Which Firebase service stores documents in collections?',
        ['Cloud Firestore', 'Firebase Hosting', 'Crashlytics', 'Remote Config'],
        0,
      ),
      (
        'A student is 20 m away and the radius is 25 m. The student is…',
        [
          'Inside the allowed area',
          'Outside the allowed area',
          'Absent',
          'Expired',
        ],
        0,
      ),
      (
        'Which animation needs an AnimationController?',
        [
          'Explicit animation',
          'AnimatedContainer',
          'AnimatedOpacity',
          'AnimatedSwitcher',
        ],
        0,
      ),
    ];
    setState(() {
      for (var i = 0; i < _questionCount; i++) {
        _questionControllers[i].text = samples[i].$1;
        for (var j = 0; j < _optionCount; j++) {
          _optionControllers[i][j].text = samples[i].$2[j];
        }
        _correctIndexes[i] = samples[i].$3;
      }
    });
  }

  void _save() {
    final questions = <QuizQuestionModel>[];
    for (var i = 0; i < _questionCount; i++) {
      final question = QuizQuestionModel(
        question: _questionControllers[i].text.trim(),
        options: _optionControllers[i]
            .map((controller) => controller.text.trim())
            .toList(),
        correctIndex: _correctIndexes[i],
      );
      if (!question.isValid) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Question ${i + 1} is incomplete. Fill the question and '
              'all 4 options.',
            ),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }
      questions.add(question);
    }
    Navigator.pop(context, questions);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Create Quiz Questions',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
        actions: [
          TextButton(
            onPressed: _fillSampleQuestions,
            child: const Text('Fill Sample'),
          ),
        ],
      ),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              'Create exactly 5 multiple-choice questions. Tap the circle '
              'next to the correct option for each question.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _questionCount,
              itemBuilder: (context, i) => Card(
                margin: const EdgeInsets.only(bottom: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _questionControllers[i],
                        decoration: InputDecoration(
                          labelText: 'Question ${i + 1}',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (var j = 0; j < _optionCount; j++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              IconButton(
                                tooltip: 'Mark as correct answer',
                                icon: Icon(
                                  _correctIndexes[i] == j
                                      ? Icons.check_circle
                                      : Icons.radio_button_unchecked,
                                  color: _correctIndexes[i] == j
                                      ? AppColors.secondary
                                      : AppColors.textSecondary,
                                ),
                                onPressed: () =>
                                    setState(() => _correctIndexes[i] = j),
                              ),
                              Expanded(
                                child: TextField(
                                  controller: _optionControllers[i][j],
                                  decoration: InputDecoration(
                                    labelText: 'Option ${j + 1}',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Save 5 Questions',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
