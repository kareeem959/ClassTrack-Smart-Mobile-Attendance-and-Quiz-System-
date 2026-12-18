import 'package:class_track/core/utils/attendance_logic.dart';
import 'package:flutter_test/flutter_test.dart';

/// Unit tests for the pure attendance rules (P7).
/// No device, emulator or Firebase is needed.
void main() {
  group('isWithinRadius', () {
    test('accepts a distance inside the radius', () {
      expect(isWithinRadius(10, 25), isTrue);
    });

    test('accepts the boundary distance == radius', () {
      expect(isWithinRadius(25, 25), isTrue);
    });

    test('rejects a distance outside the radius', () {
      expect(isWithinRadius(25.1, 25), isFalse);
    });
  });

  group('session expiry', () {
    final start = DateTime(2026, 12, 18, 10, 0);
    final expiry = start.add(const Duration(minutes: 2));

    test('session is active during the two minutes', () {
      expect(
        isSessionActive(start.add(const Duration(seconds: 60)), start, expiry),
        isTrue,
      );
    });

    test('session is expired at and after the expiry time', () {
      expect(isSessionExpired(expiry, expiry), isTrue);
      expect(
        isSessionExpired(expiry.add(const Duration(seconds: 1)), expiry),
        isTrue,
      );
      expect(isSessionActive(expiry, start, expiry), isFalse);
    });

    test('remaining seconds never go negative', () {
      expect(remainingSeconds(start, expiry), 120);
      expect(
        remainingSeconds(expiry.add(const Duration(minutes: 5)), expiry),
        0,
      );
    });
  });

  group('one record per student', () {
    test('record id is deterministic per session and student', () {
      expect(attendanceRecordId('s1', 'u1'), 's1_u1');
      expect(attendanceRecordId('s1', 'u1'), attendanceRecordId('s1', 'u1'));
      expect(
        attendanceRecordId('s1', 'u1'),
        isNot(attendanceRecordId('s1', 'u2')),
      );
    });

    test('already recorded attempt is rejected first', () {
      final decision = evaluatePunch(
        now: DateTime(2026, 12, 18, 10, 1),
        expiryTime: DateTime(2026, 12, 18, 10, 2),
        distanceMeters: 5,
        radiusMeters: 25,
        alreadyRecorded: true,
      );
      expect(decision, PunchDecision.alreadyRecorded);
    });
  });

  group('evaluatePunch', () {
    final expiry = DateTime(2026, 12, 18, 10, 2);

    test('accepts inside radius before expiry', () {
      expect(
        evaluatePunch(
          now: DateTime(2026, 12, 18, 10, 1),
          expiryTime: expiry,
          distanceMeters: 25,
          radiusMeters: 25,
          alreadyRecorded: false,
        ),
        PunchDecision.accepted,
      );
    });

    test('rejects outside the allowed area', () {
      expect(
        evaluatePunch(
          now: DateTime(2026, 12, 18, 10, 1),
          expiryTime: expiry,
          distanceMeters: 80,
          radiusMeters: 25,
          alreadyRecorded: false,
        ),
        PunchDecision.outsideArea,
      );
    });

    test('rejects after the session expires', () {
      expect(
        evaluatePunch(
          now: DateTime(2026, 12, 18, 10, 3),
          expiryTime: expiry,
          distanceMeters: 5,
          radiusMeters: 25,
          alreadyRecorded: false,
        ),
        PunchDecision.sessionExpired,
      );
    });
  });

  group('quiz score', () {
    test('counts correct answers out of five', () {
      expect(calculateQuizScore([0, 1, 2, 3, 0], [0, 1, 2, 3, 0]), 5);
      expect(calculateQuizScore([0, 0, 0, 0, 0], [0, 1, 2, 3, 0]), 2);
      expect(calculateQuizScore([1, 1, 1, 1, 1], [0, 0, 0, 0, 0]), 0);
    });

    test('all questions must be answered before submitting', () {
      expect(allQuestionsAnswered([0, 1, 2, 3, 0], 5), isTrue);
      expect(allQuestionsAnswered([0, 1, null, 3, 0], 5), isFalse);
      expect(allQuestionsAnswered([0, 1], 5), isFalse);
    });
  });

  group('QR join code parsing (AI feature)', () {
    test('extracts the code from a ClassTrack QR payload', () {
      expect(parseJoinCodeFromQr('CLASSTRACK:JOIN:A7K3F9'), 'A7K3F9');
      expect(joinQrPayload('a7k3f9'), 'CLASSTRACK:JOIN:A7K3F9');
    });

    test('accepts a plain code and rejects invalid text', () {
      expect(parseJoinCodeFromQr(' a7k3f9 '), 'A7K3F9');
      expect(parseJoinCodeFromQr('hello world'), isNull);
      expect(parseJoinCodeFromQr(''), isNull);
    });
  });
}
