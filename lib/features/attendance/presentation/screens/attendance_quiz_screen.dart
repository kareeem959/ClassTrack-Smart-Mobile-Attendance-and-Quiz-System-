import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/attendance_session_model.dart';
import '../../logic/attendance_cubit.dart';
import '../../logic/attendance_state.dart';
import '../widgets/quiz_view.dart';
import '../widgets/session_banner_widget.dart';
import 'quiz_result_screen.dart';

/// Mode 2 in-app quiz (FR5). The five questions come from the session
/// document in Firestore; answers are submitted through the ViewModel
/// and the score out of 5 is saved with the attendance record.
class AttendanceQuizScreen extends StatelessWidget {
  final AttendanceSessionModel session;
  final String studentId;
  final String studentName;
  final String studentCode;
  final String className;

  const AttendanceQuizScreen({
    super.key,
    required this.session,
    required this.studentId,
    required this.studentName,
    required this.studentCode,
    required this.className,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Attendance Quiz',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
      ),
      body: StreamBuilder<AttendanceSessionModel?>(
        // If the teacher closes the session mid-quiz, the student
        // sees the closed state upfront instead of a submit error.
        stream: context.read<AttendanceCubit>().watchSession(session.id),
        builder: (context, sessionSnapshot) {
          final liveSession = sessionSnapshot.data ?? session;
          if (liveSession.isClosed) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                children: [
                  SessionBannerWidget(
                    isActive: false,
                    inactiveText: 'Session Closed',
                  ),
                  SizedBox(height: 24),
                  Text(
                    'The teacher closed this session. '
                    'Attendance is no longer open.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            );
          }
          return _buildQuiz(context, liveSession);
        },
      ),
    );
  }

  Widget _buildQuiz(BuildContext context, AttendanceSessionModel session) {
    return BlocConsumer<AttendanceCubit, AttendanceState>(
      listener: (context, state) {
        if (state is QuizSubmittedSuccess) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => QuizResultScreen(
                className: className,
                score: state.record.quizScore ?? 0,
                totalQuestions: session.quizQuestions.length,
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
        if (session.quizQuestions.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'This quiz session has no questions. '
                'Please tell your teacher.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return QuizView(
          questions: session.quizQuestions,
          expiryTime: session.expiryTime,
          totalSeconds: session.durationMinutes * 60,
          isSubmitting: state is AttendanceLoading,
          onSubmit: (answers) {
            context.read<AttendanceCubit>().submitQuizAnswers(
              session: session,
              studentId: studentId,
              studentName: studentName,
              studentCode: studentCode,
              answers: answers,
            );
          },
        );
      },
    );
  }
}
