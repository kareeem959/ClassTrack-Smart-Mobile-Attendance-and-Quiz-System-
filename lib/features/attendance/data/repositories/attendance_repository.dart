import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/services/location_service.dart';
import '../../../../core/utils/attendance_logic.dart';
import '../models/attendance_record_model.dart';
import '../models/attendance_session_model.dart';
import '../models/quiz_question_model.dart';

/// Error with a student-friendly message and the decision behind it,
/// so the UI can colour the punch-in button and show the right text.
class AttendanceException implements Exception {
  final String message;
  final PunchDecision? decision;

  const AttendanceException(this.message, {this.decision});

  @override
  String toString() => message;
}

/// Repository layer for attendance (MVVM + Repository, FR9).
///
/// All Firestore and location code for attendance lives here, never in
/// widgets. Firestore is injected through the constructor so tests can
/// subclass this repository with a hand-written fake (P7) without
/// touching Firebase.
class AttendanceRepository {
  final FirebaseFirestore? _injectedFirestore;

  AttendanceRepository({FirebaseFirestore? firestore})
    : _injectedFirestore = firestore;

  FirebaseFirestore get _firestore =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _sessions =>
      _firestore.collection('attendance_sessions');

  CollectionReference<Map<String, dynamic>> get _records =>
      _firestore.collection('attendance_records');

  /// Teacher starts a session (FR3) with a chosen length of
  /// [durationMinutes] (1-10, default the brief's 2 minutes) and
  /// radius. For Mode 2 the five quiz questions are stored inside
  /// the session document (FR5).
  Future<String> startSession({
    required String classId,
    required String teacherId,
    required AttendanceMode mode,
    required double radius,
    int durationMinutes = defaultSessionDurationMinutes,
    List<QuizQuestionModel> quizQuestions = const [],
  }) async {
    if (durationMinutes < minSessionDurationMinutes ||
        durationMinutes > maxSessionDurationMinutes) {
      throw const AttendanceException(
        'Session length must be between 1 and 10 minutes.',
      );
    }
    if (mode == AttendanceMode.quiz &&
        (quizQuestions.length != 5 ||
            quizQuestions.any((question) => !question.isValid))) {
      throw const AttendanceException(
        'Please create exactly 5 complete quiz questions first.',
      );
    }

    final position = await LocationService.getCurrentLocation();
    final startTime = DateTime.now();
    final expiryTime = sessionExpiryTime(startTime, durationMinutes);
    final docRef = _sessions.doc();

    final session = AttendanceSessionModel(
      id: docRef.id,
      classId: classId,
      teacherId: teacherId,
      mode: mode,
      latitude: position.latitude,
      longitude: position.longitude,
      radius: radius,
      startTime: startTime,
      expiryTime: expiryTime,
      durationMinutes: durationMinutes,
      status: 'active',
      quizQuestions: mode == AttendanceMode.quiz ? quizQuestions : const [],
    );

    await docRef.set(session.toMap());
    return docRef.id;
  }

  /// The currently active session for a class, if any.
  Future<AttendanceSessionModel?> findActiveSession(String classId) async {
    final query = await _sessions
        .where('classId', isEqualTo: classId)
        .where('status', isEqualTo: 'active')
        .get();
    final now = DateTime.now();
    for (final doc in query.docs) {
      final session = AttendanceSessionModel.fromMap(doc.data(), doc.id);
      if (session.isActiveAt(now)) return session;
    }
    return null;
  }

  /// Live session updates for the teacher dashboard (FR8).
  Stream<AttendanceSessionModel?> watchSession(String sessionId) {
    return _sessions.doc(sessionId).snapshots().map((doc) {
      final data = doc.data();
      return data == null ? null : AttendanceSessionModel.fromMap(data, doc.id);
    });
  }

  /// Live attendance list for the teacher dashboard (FR8). Includes
  /// quiz scores for Mode 2 sessions.
  Stream<List<AttendanceRecordModel>> watchRecords(
    String sessionId, {
    String? teacherId,
  }) {
    var query = _records.where('sessionId', isEqualTo: sessionId);
    if (teacherId != null) {
      // Matches the Security Rules: a teacher lists only own records.
      query = query.where('teacherId', isEqualTo: teacherId);
    }
    // No orderBy: avoids needing a composite index; sorted in memory.
    return query.snapshots().map((snapshot) {
      final records = snapshot.docs
          .map((doc) => AttendanceRecordModel.fromMap(doc.data()))
          .toList();
      records.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return records;
    });
  }

  /// All sessions a teacher has run, newest first (Attendance tab).
  Stream<List<AttendanceSessionModel>> watchTeacherSessions(String teacherId) {
    return _sessions.where('teacherId', isEqualTo: teacherId).snapshots().map((
      snapshot,
    ) {
      final sessions = snapshot.docs
          .map((doc) => AttendanceSessionModel.fromMap(doc.data(), doc.id))
          .toList();
      sessions.sort((a, b) => b.startTime.compareTo(a.startTime));
      return sessions;
    });
  }

  /// A student's own attendance history, newest first (Attendance tab).
  Stream<List<AttendanceRecordModel>> watchStudentRecords(String studentId) {
    return _records.where('studentId', isEqualTo: studentId).snapshots().map((
      snapshot,
    ) {
      final records = snapshot.docs
          .map((doc) => AttendanceRecordModel.fromMap(doc.data()))
          .toList();
      records.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return records;
    });
  }

  /// Student's current distance from the teacher, shown before
  /// punching in (FR4). Location code stays in the repository (FR9).
  Future<double> currentDistance(AttendanceSessionModel session) async {
    final position = await LocationService.getCurrentLocation();
    return LocationService.calculateDistance(
      startLatitude: session.latitude,
      startLongitude: session.longitude,
      endLatitude: position.latitude,
      endLongitude: position.longitude,
    );
  }

  /// Teacher closes the session early. Records stay readable so quiz
  /// results remain visible after the session closes (FR8).
  Future<void> closeSession(String sessionId) async {
    await _sessions.doc(sessionId).update({
      'status': 'closed',
      'closedAt': DateTime.now().millisecondsSinceEpoch,
    });
  }

  /// Latest session per class, live, for the student class-list
  /// indicator (green active / red recently expired / none).
  /// Returns a map of classId -> latest session (by start time).
  Stream<Map<String, AttendanceSessionModel>> watchLatestSessionsForClasses(
    List<String> classIds,
  ) {
    if (classIds.isEmpty) {
      return Stream.value(const <String, AttendanceSessionModel>{});
    }
    // Firestore whereIn accepts at most 30 values per query.
    final chunks = <List<String>>[];
    for (var i = 0; i < classIds.length; i += 30) {
      chunks.add(
        classIds.sublist(
          i,
          i + 30 > classIds.length ? classIds.length : i + 30,
        ),
      );
    }
    final controller = StreamController<Map<String, AttendanceSessionModel>>();
    final latestByChunk = <int, Map<String, AttendanceSessionModel>>{};
    final subscriptions = <StreamSubscription<dynamic>>[];

    void emitMerged() {
      final merged = <String, AttendanceSessionModel>{};
      for (final chunkMap in latestByChunk.values) {
        chunkMap.forEach((classId, session) {
          final current = merged[classId];
          if (current == null || session.startTime.isAfter(current.startTime)) {
            merged[classId] = session;
          }
        });
      }
      if (!controller.isClosed) controller.add(merged);
    }

    for (var index = 0; index < chunks.length; index++) {
      final chunkIndex = index;
      subscriptions.add(
        _sessions
            .where('classId', whereIn: chunks[chunkIndex])
            .snapshots()
            .listen(
              (snapshot) {
                final latest = <String, AttendanceSessionModel>{};
                for (final doc in snapshot.docs) {
                  final session = AttendanceSessionModel.fromMap(
                    doc.data(),
                    doc.id,
                  );
                  final current = latest[session.classId];
                  if (current == null ||
                      session.startTime.isAfter(current.startTime)) {
                    latest[session.classId] = session;
                  }
                }
                latestByChunk[chunkIndex] = latest;
                emitMerged();
              },
              onError: (Object error) {
                if (!controller.isClosed) controller.addError(error);
              },
            ),
      );
    }
    controller.onCancel = () async {
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
    };
    return controller.stream;
  }

  /// Mode 1: student punches in (FR4). Accepted and rejected attempts
  /// are both saved once (FR6); the returned/thrown result tells the UI
  /// exactly which message to show.
  Future<AttendanceRecordModel> punchIn({
    required AttendanceSessionModel session,
    required String studentId,
    required String studentName,
    required String studentCode,
  }) async {
    final check = await _checkAttempt(session, studentId);
    final record = _buildRecord(
      session: session,
      studentId: studentId,
      studentName: studentName,
      studentCode: studentCode,
      latitude: check.latitude,
      longitude: check.longitude,
      distance: check.distance,
      decision: check.decision,
    );
    await _saveRecord(record);

    if (check.decision != PunchDecision.accepted) {
      throw AttendanceException(
        punchDecisionMessage(check.decision, check.distance),
        decision: check.decision,
      );
    }
    return record;
  }

  /// Mode 2, step 1: verify the student is inside the radius before
  /// showing the quiz. An outside attempt is saved as rejected, exactly
  /// like Mode 1, and uses up the student's one record.
  Future<double> verifyQuizLocation({
    required AttendanceSessionModel session,
    required String studentId,
    required String studentName,
    required String studentCode,
  }) async {
    final check = await _checkAttempt(session, studentId);
    if (check.decision != PunchDecision.accepted) {
      await _saveRecord(
        _buildRecord(
          session: session,
          studentId: studentId,
          studentName: studentName,
          studentCode: studentCode,
          latitude: check.latitude,
          longitude: check.longitude,
          distance: check.distance,
          decision: check.decision,
        ),
      );
      throw AttendanceException(
        punchDecisionMessage(check.decision, check.distance),
        decision: check.decision,
      );
    }
    return check.distance;
  }

  /// Mode 2, step 2: submit the five answers before expiry (FR5).
  /// Location, expiry and the one-record rule are checked again here,
  /// and the score out of 5 is saved with the record (FR6). The same
  /// checks are repeated by Firestore Security Rules (FR7).
  Future<AttendanceRecordModel> submitQuizAnswers({
    required AttendanceSessionModel session,
    required String studentId,
    required String studentName,
    required String studentCode,
    required List<int?> answers,
  }) async {
    if (!allQuestionsAnswered(answers, session.quizQuestions.length)) {
      throw const AttendanceException(
        'Please answer all 5 questions before submitting.',
      );
    }

    final check = await _checkAttempt(session, studentId);
    final score = calculateQuizScore(
      answers,
      session.quizQuestions.map((q) => q.correctIndex).toList(),
    );
    final record = _buildRecord(
      session: session,
      studentId: studentId,
      studentName: studentName,
      studentCode: studentCode,
      latitude: check.latitude,
      longitude: check.longitude,
      distance: check.distance,
      decision: check.decision,
      quizScore: score,
      quizAnswers: answers.map((answer) => answer ?? -1).toList(),
      isQuizSubmitted: true,
    );
    await _saveRecord(record);

    if (check.decision != PunchDecision.accepted) {
      throw AttendanceException(
        punchDecisionMessage(check.decision, check.distance),
        decision: check.decision,
      );
    }
    return record;
  }

  /// Shared checks: already recorded, expired, then distance/radius.
  Future<_AttemptCheck> _checkAttempt(
    AttendanceSessionModel session,
    String studentId,
  ) async {
    final recordId = attendanceRecordId(session.id, studentId);
    final existing = await _records.doc(recordId).get();
    if (existing.exists) {
      throw AttendanceException(
        punchDecisionMessage(PunchDecision.alreadyRecorded, 0),
        decision: PunchDecision.alreadyRecorded,
      );
    }

    if (isSessionExpired(DateTime.now(), session.expiryTime) ||
        session.status != 'active') {
      throw AttendanceException(
        punchDecisionMessage(PunchDecision.sessionExpired, 0),
        decision: PunchDecision.sessionExpired,
      );
    }

    final position = await LocationService.getCurrentLocation();
    final distance = LocationService.calculateDistance(
      startLatitude: session.latitude,
      startLongitude: session.longitude,
      endLatitude: position.latitude,
      endLongitude: position.longitude,
    );

    final decision = evaluatePunch(
      now: DateTime.now(),
      expiryTime: session.expiryTime,
      distanceMeters: distance,
      radiusMeters: session.radius,
      alreadyRecorded: false,
    );

    return _AttemptCheck(
      latitude: position.latitude,
      longitude: position.longitude,
      distance: distance,
      decision: decision,
    );
  }

  AttendanceRecordModel _buildRecord({
    required AttendanceSessionModel session,
    required String studentId,
    required String studentName,
    required String studentCode,
    required double latitude,
    required double longitude,
    required double distance,
    required PunchDecision decision,
    int? quizScore,
    List<int> quizAnswers = const [],
    bool isQuizSubmitted = false,
  }) {
    return AttendanceRecordModel(
      sessionId: session.id,
      classId: session.classId,
      teacherId: session.teacherId,
      studentId: studentId,
      studentName: studentName,
      studentCode: studentCode,
      timestamp: DateTime.now(),
      latitude: latitude,
      longitude: longitude,
      distance: distance,
      status: decision == PunchDecision.accepted ? 'present' : 'rejected',
      quizScore: quizScore,
      quizAnswers: quizAnswers,
      isQuizSubmitted: isQuizSubmitted,
    );
  }

  Future<void> _saveRecord(AttendanceRecordModel record) async {
    final recordId = attendanceRecordId(record.sessionId, record.studentId);
    await _records.doc(recordId).set(record.toMap());
  }
}

class _AttemptCheck {
  final double latitude;
  final double longitude;
  final double distance;
  final PunchDecision decision;

  const _AttemptCheck({
    required this.latitude,
    required this.longitude,
    required this.distance,
    required this.decision,
  });
}
