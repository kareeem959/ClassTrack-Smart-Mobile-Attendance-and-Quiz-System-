import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../classes/data/models/class_model.dart';
import '../../data/models/attendance_session_model.dart';
import '../../data/models/quiz_question_model.dart';
import '../../logic/attendance_cubit.dart';
import '../../logic/attendance_state.dart';
import 'quiz_editor_screen.dart';
import 'teacher_active_session_screen.dart';

/// Teacher starts a session (FR3), choosing mode, allowed radius and
/// length in minutes (default 2). Mode 2 first requires
/// creating the five quiz questions in the app (FR5).
class StartAttendanceScreen extends StatefulWidget {
  final ClassModel classData;

  const StartAttendanceScreen({super.key, required this.classData});

  @override
  State<StartAttendanceScreen> createState() => _StartAttendanceScreenState();
}

class _StartAttendanceScreenState extends State<StartAttendanceScreen> {
  AttendanceMode _selectedMode = AttendanceMode.punchIn;
  double _radius = 25.0;
  double _durationMinutes = 2;
  List<QuizQuestionModel> _quizQuestions = const [];

  Future<void> _openQuizEditor() async {
    final questions = await Navigator.push<List<QuizQuestionModel>>(
      context,
      MaterialPageRoute(
        builder: (_) => QuizEditorScreen(initialQuestions: _quizQuestions),
      ),
    );
    if (questions != null && mounted) {
      setState(() => _quizQuestions = questions);
    }
  }

  void _startSession() {
    if (_selectedMode == AttendanceMode.quiz && _quizQuestions.length != 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Create the 5 quiz questions first.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    context.read<AttendanceCubit>().startSession(
      classId: widget.classData.id,
      teacherId: widget.classData.teacherId,
      mode: _selectedMode,
      radius: _radius,
      durationMinutes: _durationMinutes.toInt(),
      quizQuestions: _quizQuestions,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Start Attendance',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
      ),
      body: BlocConsumer<AttendanceCubit, AttendanceState>(
        listener: (context, state) {
          if (state is SessionStartedSuccess) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Session Started Successfully!'),
                backgroundColor: AppColors.secondary,
              ),
            );
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (_) => TeacherActiveSessionScreen(
                  sessionId: state.sessionId,
                  classData: widget.classData,
                  radius: _radius,
                ),
              ),
            );
          } else if (state is AttendanceError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: AppColors.error,
              ),
            );
          }
        },
        builder: (context, state) {
          final isLoading = state is AttendanceLoading;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.school, color: AppColors.primary),
                    ),
                    title: Text(
                      widget.classData.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: Text(widget.classData.description),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Select Mode',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                _buildModeOption(
                  title: 'Mode 1 — Location Punch-In',
                  subtitle: 'Student taps PUNCH IN inside the radius',
                  icon: Icons.location_on,
                  mode: AttendanceMode.punchIn,
                ),
                const SizedBox(height: 12),
                _buildModeOption(
                  title: 'Mode 2 — Location-Restricted Quiz',
                  subtitle: 'Student answers 5 in-app questions in time',
                  icon: Icons.quiz,
                  mode: AttendanceMode.quiz,
                ),
                if (_selectedMode == AttendanceMode.quiz) ...[
                  const SizedBox(height: 16),
                  Card(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ListTile(
                      leading: Icon(
                        _quizQuestions.length == 5
                            ? Icons.check_circle
                            : Icons.edit_note,
                        color: _quizQuestions.length == 5
                            ? AppColors.secondary
                            : AppColors.primary,
                      ),
                      title: Text(
                        _quizQuestions.length == 5
                            ? '5 quiz questions ready'
                            : 'Quiz questions not created yet',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: const Text(
                        'Questions are stored in Firestore with the session.',
                      ),
                      trailing: ElevatedButton(
                        onPressed: _openQuizEditor,
                        child: Text(
                          _quizQuestions.length == 5 ? 'Edit' : 'Create',
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Allowed Radius (meters)',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${_radius.toInt()} m',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _radius,
                  min: 10,
                  max: 200,
                  divisions: 19,
                  label: '${_radius.toInt()} m',
                  activeColor: AppColors.primary,
                  onChanged: (value) => setState(() => _radius = value),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Session Length (minutes)',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${_durationMinutes.toInt()} min',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _durationMinutes,
                  min: 1,
                  max: 10,
                  divisions: 9,
                  label: '${_durationMinutes.toInt()} min',
                  activeColor: AppColors.primary,
                  onChanged: (value) =>
                      setState(() => _durationMinutes = value),
                ),
                Text(
                  'The session lasts ${_durationMinutes.toInt()} '
                  '${_durationMinutes.toInt() == 1 ? 'minute' : 'minutes'} '
                  'and records your current GPS location as the centre '
                  'of the allowed area. Give Mode 2 quizzes more time '
                  'so students can think.',
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: isLoading ? null : _startSession,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text(
                            'Start Session',
                            style: TextStyle(
                              fontSize: 18,
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildModeOption({
    required String title,
    required String subtitle,
    required IconData icon,
    required AttendanceMode mode,
  }) {
    final isSelected = _selectedMode == mode;
    // Implicit animation (P5): selection colour animates smoothly.
    return GestureDetector(
      onTap: () => setState(() => _selectedMode = mode),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withValues(alpha: 0.08)
              : Colors.white,
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.border,
            width: 2,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: isSelected ? AppColors.primary : AppColors.textSecondary,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              const Icon(Icons.check_circle, color: AppColors.primary),
          ],
        ),
      ),
    );
  }
}
