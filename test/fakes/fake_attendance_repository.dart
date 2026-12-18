import 'package:class_track/core/utils/attendance_logic.dart';
import 'package:class_track/features/attendance/data/models/attendance_record_model.dart';
import 'package:class_track/features/attendance/data/models/attendance_session_model.dart';
import 'package:class_track/features/attendance/data/models/quiz_question_model.dart';
import 'package:class_track/features/attendance/data/repositories/attendance_repository.dart';

/// Hand-written fake repository for tests (P7).
///
/// It extends the real repository (whose constructor does not touch
/// Firebase) and overrides every method, so ViewModel and widget tests
/// run with no Firebase, no device and no network.
class FakeAttendanceRepository extends AttendanceRepository {
  /// When set, punch-in/quiz verification throws this decision.
  PunchDecision? failureDecision;
  double fakeDistance = 10;

  int punchInCalls = 0;
  int submitQuizCalls = 0;

  AttendanceRecordModel _record(
    AttendanceSessionModel session,
    String studentId,
    String studentName,
    String studentCode, {
    int? quizScore,
  }) {
    return AttendanceRecordModel(
      sessionId: session.id,
      classId: session.classId,
      teacherId: session.teacherId,
      studentId: studentId,
      studentName: studentName,
      studentCode: studentCode,
      timestamp: DateTime.now(),
      distance: fakeDistance,
      status: 'present',
      quizScore: quizScore,
      isQuizSubmitted: quizScore != null,
    );
  }

  void _throwIfFailing() {
    final decision = failureDecision;
    if (decision != null) {
      throw AttendanceException(
        punchDecisionMessage(decision, fakeDistance),
        decision: decision,
      );
    }
  }

  @override
  Future<AttendanceRecordModel> punchIn({
    required AttendanceSessionModel session,
    required String studentId,
    required String studentName,
    required String studentCode,
  }) async {
    punchInCalls++;
    _throwIfFailing();
    return _record(session, studentId, studentName, studentCode);
  }

  @override
  Future<double> verifyQuizLocation({
    required AttendanceSessionModel session,
    required String studentId,
    required String studentName,
    required String studentCode,
  }) async {
    _throwIfFailing();
    return fakeDistance;
  }

  @override
  Future<AttendanceRecordModel> submitQuizAnswers({
    required AttendanceSessionModel session,
    required String studentId,
    required String studentName,
    required String studentCode,
    required List<int?> answers,
  }) async {
    submitQuizCalls++;
    _throwIfFailing();
    final score = calculateQuizScore(
      answers,
      session.quizQuestions.map((q) => q.correctIndex).toList(),
    );
    return _record(
      session,
      studentId,
      studentName,
      studentCode,
      quizScore: score,
    );
  }

  @override
  Stream<AttendanceSessionModel?> watchSession(String sessionId) {
    // No live updates in tests; screens keep the session they were
    // given, exactly like a session that has not changed.
    return Stream<AttendanceSessionModel?>.value(null);
  }

  @override
  Stream<Map<String, AttendanceSessionModel>> watchLatestSessionsForClasses(
    List<String> classIds,
  ) {
    return Stream.value(const <String, AttendanceSessionModel>{});
  }

  @override
  Future<double> currentDistance(AttendanceSessionModel session) async {
    return fakeDistance;
  }

  @override
  Future<String> startSession({
    required String classId,
    required String teacherId,
    required AttendanceMode mode,
    required double radius,
    int durationMinutes = 2,
    List<QuizQuestionModel> quizQuestions = const [],
  }) async {
    return 'fake-session-id';
  }
}

/// A session that is active for the next two minutes.
AttendanceSessionModel fakeSession({
  AttendanceMode mode = AttendanceMode.punchIn,
  List<QuizQuestionModel> quizQuestions = const [],
}) {
  final now = DateTime.now();
  return AttendanceSessionModel(
    id: 'session1',
    classId: 'class1',
    teacherId: 'teacher1',
    mode: mode,
    latitude: 30.0,
    longitude: 31.0,
    radius: 25,
    startTime: now,
    expiryTime: now.add(const Duration(minutes: 2)),
    status: 'active',
    quizQuestions: quizQuestions,
  );
}

List<QuizQuestionModel> fakeQuizQuestions() {
  return List.generate(
    5,
    (i) => QuizQuestionModel(
      question: 'Question ${i + 1}?',
      options: const ['Correct', 'Wrong A', 'Wrong B', 'Wrong C'],
      correctIndex: 0,
    ),
  );
}
