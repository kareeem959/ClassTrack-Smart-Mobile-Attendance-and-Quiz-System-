import 'package:class_track/core/utils/attendance_logic.dart';
import 'package:class_track/features/attendance/data/models/attendance_record_model.dart';
import 'package:class_track/features/attendance/data/models/attendance_session_model.dart';
import 'package:class_track/features/auth/data/models/user_model.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tests for the v3 changes: teacher-chosen session duration,
/// class-card session indicator timing, stored quiz answers, and
/// the profile photo field round-trip.
void main() {
  group('session duration', () {
    final start = DateTime(2026, 12, 18, 10, 0);

    test('default two minutes', () {
      expect(
        sessionExpiryTime(start, defaultSessionDurationMinutes),
        start.add(const Duration(minutes: 2)),
      );
    });

    test('teacher can give a quiz more time', () {
      expect(
        sessionExpiryTime(start, 7),
        start.add(const Duration(minutes: 7)),
      );
    });

    test('duration is clamped to 1..10 minutes', () {
      expect(
        sessionExpiryTime(start, 0),
        start.add(const Duration(minutes: 1)),
      );
      expect(
        sessionExpiryTime(start, 30),
        start.add(const Duration(minutes: 10)),
      );
    });
  });

  group('session indicator', () {
    final start = DateTime(2026, 12, 18, 10, 0);
    final expiry = start.add(const Duration(minutes: 5));

    SessionIndicator at(
      DateTime now, {
      String status = 'active',
      DateTime? closedAt,
    }) {
      return sessionIndicator(
        now: now,
        startTime: start,
        expiryTime: expiry,
        status: status,
        closedAt: closedAt,
      );
    }

    test('green while the session is active', () {
      expect(
        at(start.add(const Duration(minutes: 1))),
        SessionIndicator.active,
      );
    });

    test('red for five minutes after expiry, then none', () {
      expect(at(expiry), SessionIndicator.expiredRecently);
      expect(
        at(expiry.add(const Duration(minutes: 4, seconds: 59))),
        SessionIndicator.expiredRecently,
      );
      expect(at(expiry.add(const Duration(minutes: 5))), SessionIndicator.none);
    });

    test('teacher closing early turns red from the close time', () {
      final closedAt = start.add(const Duration(minutes: 2));
      expect(
        at(closedAt, status: 'closed', closedAt: closedAt),
        SessionIndicator.expiredRecently,
      );
      expect(
        at(
          closedAt.add(const Duration(minutes: 5)),
          status: 'closed',
          closedAt: closedAt,
        ),
        SessionIndicator.none,
      );
    });

    test('no indicator long after the session', () {
      expect(at(start.add(const Duration(hours: 2))), SessionIndicator.none);
    });
  });

  group('stored quiz answers', () {
    test('record round-trips quizAnswers through its map', () {
      final record = AttendanceRecordModel(
        sessionId: 's1',
        classId: 'c1',
        teacherId: 't1',
        studentId: 'st1',
        studentName: 'Omar',
        studentCode: '123',
        timestamp: DateTime(2026, 12, 18, 10, 1),
        distance: 5,
        status: 'present',
        quizScore: 4,
        quizAnswers: const [0, 2, 1, 3, 2],
        isQuizSubmitted: true,
      );
      final restored = AttendanceRecordModel.fromMap(record.toMap());
      expect(restored.quizAnswers, [0, 2, 1, 3, 2]);
      expect(restored.quizScore, 4);
    });

    test('old records without answers still parse', () {
      final restored = AttendanceRecordModel.fromMap({
        'sessionId': 's1',
        'studentId': 'st1',
        'status': 'present',
        'quizScore': 3,
      });
      expect(restored.quizAnswers, isEmpty);
      expect(restored.quizScore, 3);
    });
  });

  group('session model duration/closedAt', () {
    test('round-trips durationMinutes and closedAt', () {
      final start = DateTime(2026, 12, 18, 10, 0);
      final session = AttendanceSessionModel(
        id: 's1',
        classId: 'c1',
        teacherId: 't1',
        mode: AttendanceMode.quiz,
        latitude: 30,
        longitude: 31,
        radius: 25,
        startTime: start,
        expiryTime: start.add(const Duration(minutes: 7)),
        durationMinutes: 7,
        status: 'closed',
        closedAt: start.add(const Duration(minutes: 3)),
      );
      final restored = AttendanceSessionModel.fromMap(session.toMap(), 's1');
      expect(restored.durationMinutes, 7);
      expect(restored.closedAt, start.add(const Duration(minutes: 3)));
      expect(restored.isClosed, isTrue);
      expect(
        restored.isActiveAt(start.add(const Duration(minutes: 1))),
        isFalse,
      );
    });
  });

  group('profile photo field', () {
    test('user round-trips photoBase64 and copyWith replaces it', () {
      final user = UserModel(
        uid: 'u1',
        name: 'Omar',
        email: 'omar@example.com',
        role: UserRole.student,
        photoBase64: 'abc123',
        studentCode: '123',
      );
      final restored = UserModel.fromMap(user.toMap(), 'u1');
      expect(restored.photoBase64, 'abc123');
      expect(user.copyWith(photoBase64: 'xyz').photoBase64, 'xyz');
    });

    test('no photo means no photoBase64 key is written', () {
      final user = UserModel(
        uid: 'u1',
        name: 'Teacher',
        email: 't@example.com',
        role: UserRole.teacher,
      );
      expect(user.toMap().containsKey('photoBase64'), isFalse);
    });
  });
}
