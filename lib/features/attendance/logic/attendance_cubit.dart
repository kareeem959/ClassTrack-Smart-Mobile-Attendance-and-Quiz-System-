import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/models/attendance_record_model.dart';
import '../data/models/attendance_session_model.dart';
import '../data/models/quiz_question_model.dart';
import '../data/repositories/attendance_repository.dart';
import 'attendance_state.dart';

/// ViewModel for attendance (MVVM, FR9). It receives its repository
/// through the constructor, so tests can pass a fake repository (P7).
/// No Firestore or location code lives here or in the widgets.
class AttendanceCubit extends Cubit<AttendanceState> {
  final AttendanceRepository _repository;

  AttendanceCubit(this._repository) : super(AttendanceInitial());

  Future<void> startSession({
    required String classId,
    required String teacherId,
    required AttendanceMode mode,
    required double radius,
    int durationMinutes = 2,
    List<QuizQuestionModel> quizQuestions = const [],
  }) async {
    emit(AttendanceLoading());
    try {
      final sessionId = await _repository.startSession(
        classId: classId,
        teacherId: teacherId,
        mode: mode,
        radius: radius,
        durationMinutes: durationMinutes,
        quizQuestions: quizQuestions,
      );
      emit(SessionStartedSuccess(sessionId));
    } on AttendanceException catch (e) {
      emit(AttendanceError(e.message, decision: e.decision));
    } catch (e) {
      emit(AttendanceError(_friendlyMessage(e)));
    }
  }

  Future<void> punchIn({
    required AttendanceSessionModel session,
    required String studentId,
    required String studentName,
    required String studentCode,
  }) async {
    emit(AttendanceLoading());
    try {
      final record = await _repository.punchIn(
        session: session,
        studentId: studentId,
        studentName: studentName,
        studentCode: studentCode,
      );
      emit(PunchInSuccess(record));
    } on AttendanceException catch (e) {
      emit(AttendanceError(e.message, decision: e.decision));
    } catch (e) {
      emit(AttendanceError(_friendlyMessage(e)));
    }
  }

  /// Mode 2 step 1: check the student is inside the radius.
  Future<void> verifyQuizLocation({
    required AttendanceSessionModel session,
    required String studentId,
    required String studentName,
    required String studentCode,
  }) async {
    emit(AttendanceLoading());
    try {
      final distance = await _repository.verifyQuizLocation(
        session: session,
        studentId: studentId,
        studentName: studentName,
        studentCode: studentCode,
      );
      emit(QuizLocationVerified(distance));
    } on AttendanceException catch (e) {
      emit(AttendanceError(e.message, decision: e.decision));
    } catch (e) {
      emit(AttendanceError(_friendlyMessage(e)));
    }
  }

  /// Mode 2 step 2: submit the five answers and save the score.
  Future<void> submitQuizAnswers({
    required AttendanceSessionModel session,
    required String studentId,
    required String studentName,
    required String studentCode,
    required List<int?> answers,
  }) async {
    emit(AttendanceLoading());
    try {
      final record = await _repository.submitQuizAnswers(
        session: session,
        studentId: studentId,
        studentName: studentName,
        studentCode: studentCode,
        answers: answers,
      );
      emit(QuizSubmittedSuccess(record));
    } on AttendanceException catch (e) {
      emit(AttendanceError(e.message, decision: e.decision));
    } catch (e) {
      emit(AttendanceError(_friendlyMessage(e)));
    }
  }

  Future<double> currentDistance(AttendanceSessionModel session) {
    return _repository.currentDistance(session);
  }

  /// Active session for a class, if one is running (student home).
  Future<AttendanceSessionModel?> findActiveSession(String classId) {
    return _repository.findActiveSession(classId);
  }

  /// Live session stream for the teacher dashboard (FR8).
  Stream<AttendanceSessionModel?> watchSession(String sessionId) {
    return _repository.watchSession(sessionId);
  }

  /// Live records stream for the teacher dashboard (FR8).
  Stream<List<AttendanceRecordModel>> watchRecords(
    String sessionId, {
    String? teacherId,
  }) {
    return _repository.watchRecords(sessionId, teacherId: teacherId);
  }

  Stream<List<AttendanceSessionModel>> watchTeacherSessions(String teacherId) {
    return _repository.watchTeacherSessions(teacherId);
  }

  Stream<List<AttendanceRecordModel>> watchStudentRecords(String studentId) {
    return _repository.watchStudentRecords(studentId);
  }

  /// Latest session per enrolled class, live (student indicators).
  Stream<Map<String, AttendanceSessionModel>> watchLatestSessionsForClasses(
    List<String> classIds,
  ) {
    return _repository.watchLatestSessionsForClasses(classIds);
  }

  Future<void> closeSession(String sessionId) {
    return _repository.closeSession(sessionId);
  }

  /// Turn raw errors (no internet, permission denied, ...) into a clear
  /// message instead of a crash (NFR3).
  String _friendlyMessage(Object error) {
    final text = error.toString();
    if (text.contains('permission-denied')) {
      return 'Permission denied by the server. The session may have '
          'expired, or you are not enrolled in this class.';
    }
    if (text.contains('network') || text.contains('unavailable')) {
      return 'No internet connection. Check your connection and try again.';
    }
    return text.replaceFirst('Exception: ', '');
  }
}
