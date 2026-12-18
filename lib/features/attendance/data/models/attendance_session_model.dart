import 'quiz_question_model.dart';

/// Mode 1 is location punch-in, Mode 2 is the location-restricted quiz.
/// (`location` is kept as an alias of punch-in for older saved data.)
enum AttendanceMode { punchIn, quiz, location }

/// An attendance session opened by the teacher (FR3). The teacher
/// chooses the length (1-10 minutes, default 2) and the radius.
class AttendanceSessionModel {
  final String id;
  final String classId;
  final String teacherId;
  final AttendanceMode mode;
  final double latitude;
  final double longitude;
  final double radius;
  final DateTime startTime;
  final DateTime expiryTime;

  /// Teacher-chosen length in minutes (1-10, default 2).
  final int durationMinutes;

  /// `active` or `closed`.
  final String status;

  /// When the teacher closed the session early, if they did.
  final DateTime? closedAt;

  /// Mode 2 only: the five questions created by the teacher (FR5).
  final List<QuizQuestionModel> quizQuestions;

  const AttendanceSessionModel({
    required this.id,
    required this.classId,
    required this.teacherId,
    required this.mode,
    required this.latitude,
    required this.longitude,
    required this.radius,
    required this.startTime,
    required this.expiryTime,
    this.durationMinutes = 2,
    required this.status,
    this.closedAt,
    this.quizQuestions = const [],
  });

  bool get isQuiz => mode == AttendanceMode.quiz;

  bool isActiveAt(DateTime now) =>
      status == 'active' &&
      !now.isBefore(startTime) &&
      now.isBefore(expiryTime);

  bool get isClosed => status == 'closed';

  factory AttendanceSessionModel.fromMap(
    Map<String, dynamic> map,
    String docId,
  ) {
    return AttendanceSessionModel(
      id: docId,
      classId: (map['classId'] ?? '') as String,
      teacherId: (map['teacherId'] ?? '') as String,
      mode: map['mode'] == 'quiz'
          ? AttendanceMode.quiz
          : AttendanceMode.punchIn,
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0,
      radius: (map['radius'] as num?)?.toDouble() ?? 25,
      startTime: DateTime.fromMillisecondsSinceEpoch(
        (map['startTime'] as num?)?.toInt() ?? 0,
      ),
      expiryTime: DateTime.fromMillisecondsSinceEpoch(
        (map['expiryTime'] as num?)?.toInt() ?? 0,
      ),
      durationMinutes:
          (map['durationMinutes'] as num?)?.toInt() ??
          (((map['expiryTime'] as num?)?.toInt() ?? 0) -
                  ((map['startTime'] as num?)?.toInt() ?? 0)) ~/
              60000,
      status: (map['status'] ?? 'active') as String,
      closedAt: map['closedAt'] is num
          ? DateTime.fromMillisecondsSinceEpoch(
              (map['closedAt'] as num).toInt(),
            )
          : null,
      quizQuestions: ((map['quizQuestions'] as List?) ?? const [])
          .whereType<Map>()
          .map(
            (q) => QuizQuestionModel.fromMap(
              q.map((key, value) => MapEntry(key.toString(), value)),
            ),
          )
          .toList(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'classId': classId,
      'teacherId': teacherId,
      'mode': isQuiz ? 'quiz' : 'punch_in',
      'latitude': latitude,
      'longitude': longitude,
      'radius': radius,
      'startTime': startTime.millisecondsSinceEpoch,
      'expiryTime': expiryTime.millisecondsSinceEpoch,
      'durationMinutes': durationMinutes,
      'status': status,
      'closedAt': closedAt?.millisecondsSinceEpoch,
      'quizQuestions': quizQuestions.map((q) => q.toMap()).toList(),
    };
  }
}
