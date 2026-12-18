import '../../../../core/utils/attendance_logic.dart';
import '../data/models/attendance_record_model.dart';

abstract class AttendanceState {}

class AttendanceInitial extends AttendanceState {}

class AttendanceLoading extends AttendanceState {}

class SessionStartedSuccess extends AttendanceState {
  final String sessionId;
  SessionStartedSuccess(this.sessionId);
}

class PunchInSuccess extends AttendanceState {
  final AttendanceRecordModel record;
  PunchInSuccess(this.record);
}

/// Mode 2: location verified, the quiz may start.
class QuizLocationVerified extends AttendanceState {
  final double distance;
  QuizLocationVerified(this.distance);
}

class QuizSubmittedSuccess extends AttendanceState {
  final AttendanceRecordModel record;
  QuizSubmittedSuccess(this.record);
}

class AttendanceError extends AttendanceState {
  final String message;

  /// Why the attempt failed, used to colour the punch-in button and
  /// trigger the shake animation on rejection (P5).
  final PunchDecision? decision;

  AttendanceError(this.message, {this.decision});
}
