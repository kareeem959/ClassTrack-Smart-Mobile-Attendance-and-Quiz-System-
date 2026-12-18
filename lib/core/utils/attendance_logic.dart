// Pure attendance rules for ClassTrack.
//
// This file has no Firebase, location or Flutter imports on purpose:
// every function can be unit-tested on its own (P7), and the same rules
// are repeated on the backend in `firestore.rules` (FR7).

/// Result of checking one attendance attempt.
enum PunchDecision { accepted, outsideArea, sessionExpired, alreadyRecorded }

/// A student is inside the allowed area when the distance is less than
/// or equal to the radius. The boundary (distance == radius) counts as
/// inside, which is covered by a unit test.
bool isWithinRadius(double distanceMeters, double radiusMeters) {
  return distanceMeters <= radiusMeters;
}

/// Teacher-chosen session length bounds (minutes). The default is the
/// brief's two minutes; Mode 2 quizzes may need longer thinking time.
const int minSessionDurationMinutes = 1;
const int maxSessionDurationMinutes = 10;
const int defaultSessionDurationMinutes = 2;

/// Expiry for a session starting at [startTime] lasting
/// [durationMinutes] (clamped to the allowed 1..10 minute range).
DateTime sessionExpiryTime(DateTime startTime, int durationMinutes) {
  final minutes = durationMinutes.clamp(
    minSessionDurationMinutes,
    maxSessionDurationMinutes,
  );
  return startTime.add(Duration(minutes: minutes));
}

/// What the student class card shows about the latest session.
enum SessionIndicator { active, expiredRecently, none }

/// How long the red "expired" indicator stays after a session ends.
const Duration expiredIndicatorWindow = Duration(minutes: 5);

/// Pure indicator rule for the student class list:
/// green while active, red for five minutes after the session ends
/// (by expiry time or by the teacher closing it early), then nothing.
SessionIndicator sessionIndicator({
  required DateTime now,
  required DateTime startTime,
  required DateTime expiryTime,
  required String status,
  DateTime? closedAt,
}) {
  if (status == 'active' &&
      !now.isBefore(startTime) &&
      now.isBefore(expiryTime)) {
    return SessionIndicator.active;
  }
  // The session ended at whichever came first: teacher close or expiry.
  var endedAt = expiryTime;
  if (status == 'closed' && closedAt != null && closedAt.isBefore(endedAt)) {
    endedAt = closedAt;
  }
  if (!now.isBefore(endedAt) &&
      now.isBefore(endedAt.add(expiredIndicatorWindow))) {
    return SessionIndicator.expiredRecently;
  }
  return SessionIndicator.none;
}

/// A session is active from its start time until (but not including)
/// its expiry time.
bool isSessionActive(DateTime now, DateTime startTime, DateTime expiryTime) {
  return !now.isBefore(startTime) && now.isBefore(expiryTime);
}

bool isSessionExpired(DateTime now, DateTime expiryTime) {
  return !now.isBefore(expiryTime);
}

/// Whole seconds left in the session, never negative.
int remainingSeconds(DateTime now, DateTime expiryTime) {
  final seconds = expiryTime.difference(now).inSeconds;
  return seconds < 0 ? 0 : seconds;
}

/// Deterministic document id for one student's record in one session.
/// Because the id is always the same, Firestore can only ever store one
/// record per student per session (FR6/FR7).
String attendanceRecordId(String sessionId, String studentId) {
  return '${sessionId}_$studentId';
}

/// Decide the outcome of a punch-in attempt from already-known values.
/// The order matters: an old record is reported first, then expiry,
/// then the radius check.
PunchDecision evaluatePunch({
  required DateTime now,
  required DateTime expiryTime,
  required double distanceMeters,
  required double radiusMeters,
  required bool alreadyRecorded,
}) {
  if (alreadyRecorded) return PunchDecision.alreadyRecorded;
  if (isSessionExpired(now, expiryTime)) return PunchDecision.sessionExpired;
  if (!isWithinRadius(distanceMeters, radiusMeters)) {
    return PunchDecision.outsideArea;
  }
  return PunchDecision.accepted;
}

/// Clear message shown to the student for each decision (FR4/NFR4).
String punchDecisionMessage(PunchDecision decision, double distanceMeters) {
  switch (decision) {
    case PunchDecision.accepted:
      return 'Accepted. You are marked present.';
    case PunchDecision.outsideArea:
      return 'Outside allowed area '
          '(${distanceMeters.toStringAsFixed(1)} m from the teacher).';
    case PunchDecision.sessionExpired:
      return 'Session expired. Attendance is closed.';
    case PunchDecision.alreadyRecorded:
      return 'Already recorded. You have already submitted attendance.';
  }
}

/// True when every question has a selected answer (FR5).
bool allQuestionsAnswered(List<int?> answers, int questionCount) {
  if (answers.length != questionCount) return false;
  return answers.every((answer) => answer != null);
}

/// Score out of the number of questions: one mark per correct answer.
int calculateQuizScore(List<int?> answers, List<int> correctIndexes) {
  var score = 0;
  for (var i = 0; i < correctIndexes.length; i++) {
    if (i < answers.length && answers[i] == correctIndexes[i]) {
      score++;
    }
  }
  return score;
}

/// Extract a 6-character join code from scanned QR text (P6).
///
/// The teacher QR contains `CLASSTRACK:JOIN:ABC123`, but a plain code is
/// also accepted so old printed codes still work. Returns null when the
/// scanned text does not contain a valid code.
String? parseJoinCodeFromQr(String rawValue) {
  final value = rawValue.trim().toUpperCase();
  final candidate = value.contains(':') ? value.split(':').last : value;
  final code = candidate.trim();
  final valid = RegExp(r'^[A-Z0-9]{6}$');
  return valid.hasMatch(code) ? code : null;
}

/// Text encoded in the teacher's join QR code.
String joinQrPayload(String joinCode) {
  return 'CLASSTRACK:JOIN:${joinCode.trim().toUpperCase()}';
}
