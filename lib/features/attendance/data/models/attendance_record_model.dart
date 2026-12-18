/// One student's attendance attempt in one session (FR6).
///
/// The document id is deterministic (`sessionId_studentId`), so a student
/// can only ever have one record per session.
class AttendanceRecordModel {
  final String sessionId;
  final String classId;
  final String teacherId;
  final String studentId;
  final String studentName;
  final String studentCode;
  final DateTime timestamp;
  final double latitude;
  final double longitude;
  final double distance;

  /// `present` or `rejected`.
  final String status;

  /// Mode 2 only: score out of 5. Null for Mode 1 punch-in.
  final int? quizScore;

  /// Mode 2 only: the option index the student chose per question,
  /// so the teacher can review answers. Empty for Mode 1 and for
  /// records saved before answers were stored.
  final List<int> quizAnswers;
  final bool isQuizSubmitted;

  const AttendanceRecordModel({
    required this.sessionId,
    this.classId = '',
    this.teacherId = '',
    required this.studentId,
    required this.studentName,
    required this.studentCode,
    required this.timestamp,
    this.latitude = 0,
    this.longitude = 0,
    required this.distance,
    required this.status,
    this.quizScore,
    this.quizAnswers = const [],
    this.isQuizSubmitted = false,
  });

  bool get isPresent => status == 'present';

  factory AttendanceRecordModel.fromMap(Map<String, dynamic> map) {
    final rawTimestamp = map['timestamp'];
    return AttendanceRecordModel(
      sessionId: (map['sessionId'] ?? '') as String,
      classId: (map['classId'] ?? '') as String,
      teacherId: (map['teacherId'] ?? '') as String,
      studentId: (map['studentId'] ?? '') as String,
      studentName: (map['studentName'] ?? '') as String,
      studentCode: (map['studentCode'] ?? '') as String,
      timestamp: rawTimestamp is num
          ? DateTime.fromMillisecondsSinceEpoch(rawTimestamp.toInt())
          : DateTime.now(),
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0,
      distance: (map['distance'] as num?)?.toDouble() ?? 0,
      status: (map['status'] ?? 'rejected') as String,
      quizScore: (map['quizScore'] as num?)?.toInt(),
      quizAnswers: ((map['quizAnswers'] as List?) ?? const [])
          .whereType<num>()
          .map((answer) => answer.toInt())
          .toList(),
      isQuizSubmitted: (map['isQuizSubmitted'] ?? false) as bool,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'sessionId': sessionId,
      'classId': classId,
      'teacherId': teacherId,
      'studentId': studentId,
      'studentName': studentName,
      'studentCode': studentCode,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'latitude': latitude,
      'longitude': longitude,
      'distance': distance,
      'status': status,
      'quizScore': quizScore,
      'quizAnswers': quizAnswers,
      'isQuizSubmitted': isQuizSubmitted,
    };
  }
}
